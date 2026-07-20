import crypto from "node:crypto";
import net from "node:net";
import { EventEmitter } from "node:events";
import { TextDecoder } from "node:util";
import { CodexSkinError } from "./errors.mjs";
import { assertLoopbackUrl, normalizePort } from "./security.mjs";

const HEADER_LIMIT = 16 * 1024;
const DEFAULT_FRAME_LIMIT = 16 * 1024 * 1024;
const UTF8_DECODER = new TextDecoder("utf-8", { fatal: true });

export class LoopbackWebSocket extends EventEmitter {
  static async connect(url, options = {}) {
    const client = new LoopbackWebSocket(url, options);
    await client.open();
    return client;
  }

  constructor(url, options = {}) {
    super();
    this.url = assertLoopbackUrl(url, ["ws:"]);
    this.timeoutMs = options.timeoutMs ?? 5_000;
    this.maxFrameBytes = options.maxFrameBytes ?? DEFAULT_FRAME_LIMIT;
    if (
      !Number.isSafeInteger(this.timeoutMs) ||
      this.timeoutMs < 1 ||
      this.timeoutMs > 2_147_483_647
    ) {
      throw new CodexSkinError(
        "E_TIMEOUT_VALUE",
        "WebSocket timeout must be a positive 32-bit integer.",
      );
    }
    if (!Number.isSafeInteger(this.maxFrameBytes) || this.maxFrameBytes < 1) {
      throw new CodexSkinError(
        "E_WS_FRAME_SIZE",
        "WebSocket frame limit must be a positive integer.",
      );
    }
    this.socket = null;
    this.readyState = "CONNECTING";
    this.buffer = Buffer.alloc(0);
    this.fragmentOpcode = null;
    this.fragments = [];
    this.fragmentBytes = 0;
    this.sentClose = false;
    this.receivedClose = false;
    this.#openPromise = null;
  }

  #openPromise;

  open() {
    if (this.#openPromise) return this.#openPromise;
    this.#openPromise = new Promise((resolve, reject) => {
      const port = normalizePort(this.url.port || 80);
      const key = crypto.randomBytes(16).toString("base64");
      const expectedAccept = crypto
        .createHash("sha1")
        .update(`${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11`)
        .digest("base64");
      let headers = Buffer.alloc(0);
      let upgraded = false;
      let settled = false;

      const socket = net.createConnection({ host: this.url.hostname, port });
      this.socket = socket;
      socket.setNoDelay(true);
      socket.setTimeout(this.timeoutMs);

      const failOpen = (error) => {
        if (settled) return;
        settled = true;
        reject(
          error instanceof CodexSkinError
            ? error
            : new CodexSkinError(
                "E_WS_CONNECT",
                "Unable to connect to the local CDP WebSocket.",
                undefined,
                { cause: error },
              ),
        );
      };

      socket.on("connect", () => {
        const requestPath = `${this.url.pathname || "/"}${this.url.search}`;
        const request = [
          `GET ${requestPath} HTTP/1.1`,
          `Host: ${this.url.hostname}:${port}`,
          "Upgrade: websocket",
          "Connection: Upgrade",
          `Sec-WebSocket-Key: ${key}`,
          "Sec-WebSocket-Version: 13",
          "",
          "",
        ].join("\r\n");
        socket.write(request, "ascii");
      });

      socket.on("data", (chunk) => {
        if (upgraded) {
          this.#consume(chunk);
          return;
        }
        headers = Buffer.concat([headers, chunk]);
        const boundary = headers.indexOf("\r\n\r\n");
        if (
          (boundary < 0 && headers.length > HEADER_LIMIT) ||
          boundary > HEADER_LIMIT
        ) {
          socket.destroy(
            new CodexSkinError(
              "E_WS_HEADERS",
              "WebSocket upgrade headers are too large.",
            ),
          );
          return;
        }
        if (boundary < 0) return;
        const head = headers.subarray(0, boundary).toString("latin1");
        const remaining = headers.subarray(boundary + 4);
        try {
          validateUpgrade(head, expectedAccept);
        } catch (error) {
          socket.destroy(error);
          return;
        }
        upgraded = true;
        settled = true;
        this.readyState = "OPEN";
        socket.setTimeout(0);
        resolve(this);
        this.emit("open");
        if (remaining.length > 0) this.#consume(remaining);
      });

      socket.on("timeout", () =>
        socket.destroy(
          new CodexSkinError("E_TIMEOUT", "WebSocket connection timed out."),
        ),
      );
      socket.on("error", (error) => {
        if (!upgraded) failOpen(error);
        this.emit("socketError", error);
      });
      socket.on("close", () => {
        const wasConnecting = this.readyState === "CONNECTING";
        this.readyState = "CLOSED";
        if (wasConnecting)
          failOpen(
            new CodexSkinError(
              "E_WS_CLOSED",
              "WebSocket closed during upgrade.",
            ),
          );
        this.emit("close");
      });
    });
    return this.#openPromise;
  }

  sendText(text) {
    if (typeof text !== "string")
      throw new TypeError("WebSocket text payload must be a string.");
    this.#writeFrame(0x1, Buffer.from(text, "utf8"));
  }

  sendJson(value) {
    this.sendText(JSON.stringify(value));
  }

  async close(code = 1000, reason = "") {
    if (this.readyState === "CLOSED") return;
    if (this.readyState === "CONNECTING") {
      this.socket?.destroy();
      return;
    }
    if (!this.sentClose) {
      const reasonBuffer = Buffer.from(reason, "utf8");
      if (reasonBuffer.length > 123)
        throw new CodexSkinError(
          "E_WS_CLOSE_REASON",
          "WebSocket close reason is too long.",
        );
      const payload = Buffer.allocUnsafe(2 + reasonBuffer.length);
      payload.writeUInt16BE(code, 0);
      reasonBuffer.copy(payload, 2);
      this.sentClose = true;
      this.readyState = "CLOSING";
      this.#writeFrame(0x8, payload, true);
    }
    if (this.receivedClose) this.socket?.end();
    await new Promise((resolve) => {
      if (this.readyState === "CLOSED") return resolve();
      const timer = setTimeout(() => {
        this.socket?.destroy();
        resolve();
      }, 250);
      timer.unref?.();
      this.once("close", () => {
        clearTimeout(timer);
        resolve();
      });
    });
  }

  #consume(chunk) {
    this.buffer =
      this.buffer.length === 0 ? chunk : Buffer.concat([this.buffer, chunk]);
    try {
      while (this.#consumeOne()) {}
    } catch (error) {
      this.emit("protocolError", error);
      this.socket?.destroy(error);
    }
  }

  #consumeOne() {
    if (this.buffer.length < 2) return false;
    const first = this.buffer[0];
    const second = this.buffer[1];
    const fin = (first & 0x80) !== 0;
    const rsv = first & 0x70;
    const opcode = first & 0x0f;
    const masked = (second & 0x80) !== 0;
    let length = second & 0x7f;
    let offset = 2;
    if (rsv !== 0)
      throw new CodexSkinError("E_WS_RSV", "Unexpected WebSocket RSV bits.");
    if (masked)
      throw new CodexSkinError(
        "E_WS_MASK",
        "Server WebSocket frames must not be masked.",
      );
    if (length === 126) {
      if (this.buffer.length < 4) return false;
      length = this.buffer.readUInt16BE(2);
      offset = 4;
    } else if (length === 127) {
      if (this.buffer.length < 10) return false;
      const largeLength = this.buffer.readBigUInt64BE(2);
      if (largeLength > BigInt(Number.MAX_SAFE_INTEGER)) {
        throw new CodexSkinError(
          "E_WS_FRAME_SIZE",
          "WebSocket frame exceeds the safe integer range.",
        );
      }
      length = Number(largeLength);
      offset = 10;
    }
    if (
      length > this.maxFrameBytes ||
      this.fragmentBytes + length > this.maxFrameBytes
    ) {
      throw new CodexSkinError(
        "E_WS_FRAME_SIZE",
        "WebSocket message exceeds the configured limit.",
      );
    }
    const isControl = opcode >= 0x8;
    if (isControl && (!fin || length > 125)) {
      throw new CodexSkinError(
        "E_WS_CONTROL",
        "Invalid fragmented or oversized WebSocket control frame.",
      );
    }
    if (this.buffer.length < offset + length) return false;
    const payload = this.buffer.subarray(offset, offset + length);
    this.buffer = this.buffer.subarray(offset + length);
    this.#handleFrame(opcode, fin, payload);
    return this.buffer.length > 0;
  }

  #handleFrame(opcode, fin, payload) {
    if (opcode === 0x8) {
      this.receivedClose = true;
      if (!this.sentClose) {
        this.sentClose = true;
        this.#writeFrame(0x8, payload, true);
      }
      this.socket?.end();
      return;
    }
    if (opcode === 0x9) {
      this.#writeFrame(0xa, payload, true);
      return;
    }
    if (opcode === 0xa) return;
    if (opcode === 0x0) {
      if (this.fragmentOpcode === null)
        throw new CodexSkinError(
          "E_WS_CONTINUATION",
          "Unexpected continuation frame.",
        );
      this.fragments.push(payload);
      this.fragmentBytes += payload.length;
      if (fin)
        this.#emitMessage(
          this.fragmentOpcode,
          Buffer.concat(this.fragments, this.fragmentBytes),
        );
      if (fin) this.#resetFragments();
      return;
    }
    if (opcode !== 0x1 && opcode !== 0x2)
      throw new CodexSkinError(
        "E_WS_OPCODE",
        `Unsupported WebSocket opcode ${opcode}.`,
      );
    if (this.fragmentOpcode !== null)
      throw new CodexSkinError(
        "E_WS_FRAGMENT",
        "New data frame arrived during a fragmented message.",
      );
    if (fin) {
      this.#emitMessage(opcode, payload);
      return;
    }
    this.fragmentOpcode = opcode;
    this.fragments = [payload];
    this.fragmentBytes = payload.length;
  }

  #emitMessage(opcode, payload) {
    if (opcode === 0x2) {
      this.emit("message", payload, false);
      return;
    }
    let text;
    try {
      text = UTF8_DECODER.decode(payload);
    } catch (error) {
      throw new CodexSkinError(
        "E_WS_UTF8",
        "WebSocket text frame contains invalid UTF-8.",
        undefined,
        { cause: error },
      );
    }
    this.emit("message", text, true);
  }

  #resetFragments() {
    this.fragmentOpcode = null;
    this.fragments = [];
    this.fragmentBytes = 0;
  }

  #writeFrame(opcode, payload, allowClosing = false) {
    if (
      this.readyState !== "OPEN" &&
      !(allowClosing && this.readyState === "CLOSING")
    ) {
      throw new CodexSkinError(
        "E_WS_STATE",
        `Cannot write WebSocket frame while ${this.readyState}.`,
      );
    }
    if (payload.length > this.maxFrameBytes) {
      throw new CodexSkinError(
        "E_WS_FRAME_SIZE",
        "WebSocket message exceeds the configured limit.",
      );
    }
    const mask = crypto.randomBytes(4);
    const length = payload.length;
    let header;
    if (length < 126) {
      header = Buffer.allocUnsafe(2);
      header[1] = 0x80 | length;
    } else if (length <= 0xffff) {
      header = Buffer.allocUnsafe(4);
      header[1] = 0x80 | 126;
      header.writeUInt16BE(length, 2);
    } else {
      header = Buffer.allocUnsafe(10);
      header[1] = 0x80 | 127;
      header.writeBigUInt64BE(BigInt(length), 2);
    }
    header[0] = 0x80 | opcode;
    const masked = Buffer.allocUnsafe(length);
    for (let index = 0; index < length; index += 1)
      masked[index] = payload[index] ^ mask[index & 3];
    this.socket.write(Buffer.concat([header, mask, masked]));
  }
}

function validateUpgrade(head, expectedAccept) {
  const lines = head.split("\r\n");
  if (!/^HTTP\/1\.[01] 101(?:\s|$)/.test(lines[0] || "")) {
    throw new CodexSkinError(
      "E_WS_UPGRADE",
      `WebSocket upgrade failed: ${lines[0] || "empty response"}`,
    );
  }
  const headers = new Map();
  for (const line of lines.slice(1)) {
    const colon = line.indexOf(":");
    if (colon <= 0) continue;
    headers.set(
      line.slice(0, colon).trim().toLowerCase(),
      line.slice(colon + 1).trim(),
    );
  }
  if (headers.get("sec-websocket-accept") !== expectedAccept) {
    throw new CodexSkinError(
      "E_WS_ACCEPT",
      "WebSocket server returned an invalid accept token.",
    );
  }
  if (!/(^|\s|,)upgrade(,|\s|$)/i.test(headers.get("connection") || "")) {
    throw new CodexSkinError(
      "E_WS_CONNECTION",
      "WebSocket upgrade is missing Connection: Upgrade.",
    );
  }
  if ((headers.get("upgrade") || "").toLowerCase() !== "websocket") {
    throw new CodexSkinError(
      "E_WS_UPGRADE_HEADER",
      "WebSocket upgrade is missing Upgrade: websocket.",
    );
  }
}
