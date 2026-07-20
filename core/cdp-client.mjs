import { EventEmitter } from "node:events";
import { CodexSkinError } from "./errors.mjs";
import { LoopbackWebSocket } from "./websocket.mjs";

export class CdpClient extends EventEmitter {
  static async connect(url, options = {}) {
    const socket = await LoopbackWebSocket.connect(url, options);
    return new CdpClient(socket, options);
  }

  constructor(socket, options = {}) {
    super();
    this.socket = socket;
    this.timeoutMs = options.commandTimeoutMs ?? 5_000;
    if (
      !Number.isSafeInteger(this.timeoutMs) ||
      this.timeoutMs < 1 ||
      this.timeoutMs > 2_147_483_647
    ) {
      throw new CodexSkinError(
        "E_TIMEOUT_VALUE",
        "CDP command timeout must be a positive 32-bit integer.",
      );
    }
    this.nextId = 1;
    this.pending = new Map();
    socket.on("message", (message, isText) => {
      if (isText) this.#onMessage(message);
    });
    socket.on("close", () =>
      this.#failPending(
        new CodexSkinError("E_CDP_CLOSED", "CDP connection closed."),
      ),
    );
    socket.on("protocolError", (error) => this.#failPending(error));
  }

  call(method, params = {}, options = {}) {
    if (typeof method !== "string" || method.length === 0)
      throw new TypeError("CDP method is required.");
    const id = this.nextId++;
    const timeoutMs = options.timeoutMs ?? this.timeoutMs;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(
          new CodexSkinError(
            "E_CDP_TIMEOUT",
            `CDP command timed out: ${method}`,
            { method, timeoutMs },
          ),
        );
      }, timeoutMs);
      timer.unref?.();
      this.pending.set(id, { resolve, reject, timer, method });
      try {
        this.socket.sendJson({ id, method, params });
      } catch (error) {
        clearTimeout(timer);
        this.pending.delete(id);
        reject(error);
      }
    });
  }

  async close() {
    this.#failPending(new CodexSkinError("E_CDP_CLOSED", "CDP client closed."));
    await this.socket.close();
  }

  #onMessage(message) {
    let value;
    try {
      value = JSON.parse(message);
    } catch (error) {
      const protocolError = new CodexSkinError(
        "E_CDP_JSON",
        "CDP returned invalid JSON.",
        undefined,
        { cause: error },
      );
      this.#failPending(protocolError);
      this.emit("protocolError", protocolError);
      return;
    }
    if (Number.isSafeInteger(value?.id)) {
      const pending = this.pending.get(value.id);
      if (!pending) return;
      this.pending.delete(value.id);
      clearTimeout(pending.timer);
      if (value.error) {
        pending.reject(
          new CodexSkinError(
            "E_CDP_COMMAND",
            value.error.message || `CDP command failed: ${pending.method}`,
            {
              method: pending.method,
              cdpCode: value.error.code,
              data: value.error.data,
            },
          ),
        );
      } else {
        pending.resolve(value.result ?? {});
      }
      return;
    }
    if (typeof value?.method === "string")
      this.emit("event", value.method, value.params ?? {});
  }

  #failPending(error) {
    for (const pending of this.pending.values()) {
      clearTimeout(pending.timer);
      pending.reject(error);
    }
    this.pending.clear();
  }
}
