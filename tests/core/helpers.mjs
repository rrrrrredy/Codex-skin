import crypto from "node:crypto";
import http from "node:http";

export async function startDiscoveryServer(responder) {
  const server = http.createServer(responder);
  await listen(server);
  return {
    server,
    port: server.address().port,
    close: () => closeServer(server),
  };
}

export async function startCdpServer(onCommand, onRequest = undefined) {
  const sockets = new Set();
  const server = http.createServer(onRequest);
  server.on("upgrade", (request, socket) => {
    sockets.add(socket);
    socket.on("close", () => sockets.delete(socket));
    const accept = crypto
      .createHash("sha1")
      .update(
        `${request.headers["sec-websocket-key"]}258EAFA5-E914-47DA-95CA-C5AB0DC85B11`,
      )
      .digest("base64");
    socket.write(
      [
        "HTTP/1.1 101 Switching Protocols",
        "Upgrade: websocket",
        "Connection: Upgrade",
        `Sec-WebSocket-Accept: ${accept}`,
        "",
        "",
      ].join("\r\n"),
    );
    let buffer = Buffer.alloc(0);
    socket.on("data", async (chunk) => {
      buffer = Buffer.concat([buffer, chunk]);
      while (true) {
        const decoded = decodeClientFrame(buffer);
        if (!decoded) break;
        buffer = decoded.rest;
        if (decoded.opcode === 0x8) {
          socket.write(encodeServerFrame(decoded.payload, 0x8));
          socket.end();
          continue;
        }
        if (decoded.opcode !== 0x1) continue;
        const command = JSON.parse(decoded.payload.toString("utf8"));
        try {
          const response = await onCommand(command, socket);
          if (response !== undefined)
            socket.write(
              encodeServerFrame(
                Buffer.from(
                  JSON.stringify({ id: command.id, result: response }),
                ),
              ),
            );
        } catch (error) {
          socket.write(
            encodeServerFrame(
              Buffer.from(
                JSON.stringify({
                  id: command.id,
                  error: { code: -32_000, message: error.message },
                }),
              ),
            ),
          );
        }
      }
    });
  });
  await listen(server);
  return {
    server,
    port: server.address().port,
    sendEvent(socket, method, params = {}) {
      socket.write(
        encodeServerFrame(Buffer.from(JSON.stringify({ method, params }))),
      );
    },
    async close() {
      for (const socket of sockets) socket.destroy();
      await closeServer(server);
    },
  };
}

export function tempRoot() {
  return process.env.CODEX_SKIN_TEST_TMP || undefined;
}

function decodeClientFrame(buffer) {
  if (buffer.length < 2) return null;
  const first = buffer[0];
  const second = buffer[1];
  const masked = (second & 0x80) !== 0;
  let length = second & 0x7f;
  let offset = 2;
  if (length === 126) {
    if (buffer.length < 4) return null;
    length = buffer.readUInt16BE(2);
    offset = 4;
  } else if (length === 127) {
    if (buffer.length < 10) return null;
    length = Number(buffer.readBigUInt64BE(2));
    offset = 10;
  }
  if (!masked) throw new Error("Client WebSocket frames must be masked.");
  if (buffer.length < offset + 4 + length) return null;
  const mask = buffer.subarray(offset, offset + 4);
  offset += 4;
  const payload = Buffer.allocUnsafe(length);
  for (let index = 0; index < length; index += 1)
    payload[index] = buffer[offset + index] ^ mask[index & 3];
  return {
    opcode: first & 0x0f,
    payload,
    rest: buffer.subarray(offset + length),
  };
}

function encodeServerFrame(payload, opcode = 0x1) {
  let header;
  if (payload.length < 126) {
    header = Buffer.from([0x80 | opcode, payload.length]);
  } else if (payload.length <= 0xffff) {
    header = Buffer.allocUnsafe(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(payload.length, 2);
  } else {
    header = Buffer.allocUnsafe(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(payload.length), 2);
  }
  return Buffer.concat([header, payload]);
}

function listen(server) {
  return new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(0, "127.0.0.1", () => {
      server.off("error", reject);
      resolve();
    });
  });
}

function closeServer(server) {
  return new Promise((resolve, reject) =>
    server.close((error) => (error ? reject(error) : resolve())),
  );
}
