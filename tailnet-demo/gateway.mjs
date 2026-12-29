import http from "node:http";
import { createTranslator, isApiPath } from "./translate.mjs";

const TRANSLATED_REQUESTS = /^application\/(json|x-www-form-urlencoded)/i;
const TRANSLATED_RESPONSES = /^(text\/(html|javascript|plain)|application\/(javascript|json|[\w.-]+\+json))/i;
const DROPPED_HEADERS = /^(x-forwarded-|x-real-ip$|forwarded$|tailscale-|if-none-match$|if-modified-since$)/i;

function translateHeaders(headers, translate) {
  return Object.fromEntries(
    Object.entries(headers)
      .filter(([name]) => !DROPPED_HEADERS.test(name))
      .map(([name, value]) => [name, Array.isArray(value) ? value.map(translate) : translate(value)]),
  );
}

async function readText(stream) {
  const chunks = [];
  for await (const chunk of stream) chunks.push(chunk);
  return Buffer.concat(chunks).toString("utf8");
}

function withBody(headers, body) {
  const { "transfer-encoding": _, ...rest } = headers;
  return { ...rest, "content-length": Buffer.byteLength(body) };
}

function hasBody(method, status) {
  return method !== "HEAD" && status !== 204 && status !== 304;
}

function answerUnavailable(res, target) {
  if (res.headersSent) return res.destroy();
  res.writeHead(502, { "content-type": "text/plain; charset=utf-8" });
  res.end(`Nothing is answering at ${target} on this Mac. Run: monoco start\n`);
}

export function createGateway({ local, shared, pickTarget }) {
  const { toLocal, toShared } = createTranslator({ local, shared });

  const openUpstream = (req, headers = {}) => {
    const target = new URL(pickTarget(req.url));
    return http.request({
      host: target.hostname,
      port: target.port,
      method: req.method,
      path: toLocal(req.url),
      headers: {
        ...translateHeaders(req.headers, toLocal),
        host: target.host,
        "accept-encoding": "identity",
        ...headers,
      },
    });
  };

  async function relayResponse(req, res, answer) {
    const headers = translateHeaders(answer.headers, toShared);
    const translated =
      TRANSLATED_RESPONSES.test(answer.headers["content-type"] ?? "") &&
      !answer.headers["content-encoding"] &&
      hasBody(req.method, answer.statusCode);
    if (!translated) {
      res.writeHead(answer.statusCode, headers);
      answer.on("error", () => res.destroy());
      answer.pipe(res);
      return;
    }
    const body = toShared(await readText(answer));
    res.writeHead(answer.statusCode, withBody(headers, body));
    res.end(body);
  }

  async function relayRequest(req, res) {
    const translated = TRANSLATED_REQUESTS.test(req.headers["content-type"] ?? "");
    const body = translated ? toLocal(await readText(req)) : null;
    const upstream = openUpstream(req, translated ? { "content-length": Buffer.byteLength(body) } : {});
    if (translated) upstream.removeHeader("transfer-encoding");
    upstream.on("error", () => answerUnavailable(res, pickTarget(req.url)));
    upstream.on("response", (answer) => {
      relayResponse(req, res, answer).catch(() => res.destroy());
    });
    res.on("close", () => upstream.destroy());
    if (translated) upstream.end(body);
    else req.pipe(upstream);
  }

  const server = http.createServer((req, res) => {
    relayRequest(req, res).catch(() => res.destroy());
  });

  server.on("upgrade", (req, socket, head) => {
    const upstream = openUpstream(req);
    socket.on("error", () => upstream.destroy());
    upstream.on("error", () => socket.destroy());
    upstream.on("response", () => socket.destroy());
    upstream.on("upgrade", (answer, upstreamSocket, upstreamHead) => {
      const lines = Object.entries(answer.headers).flatMap(([name, value]) =>
        [value].flat().map((one) => `${name}: ${one}`),
      );
      socket.write(`HTTP/1.1 101 Switching Protocols\r\n${lines.join("\r\n")}\r\n\r\n`);
      if (upstreamHead.length) socket.write(upstreamHead);
      if (head.length) upstreamSocket.write(head);
      upstreamSocket.on("error", () => socket.destroy());
      upstreamSocket.on("close", () => socket.destroy());
      socket.on("close", () => upstreamSocket.destroy());
      upstreamSocket.pipe(socket).pipe(upstreamSocket);
    });
    upstream.end();
  });

  return server;
}

export function createGateways({ local, shared }) {
  return {
    app: createGateway({
      local,
      shared,
      pickTarget: (url) => (isApiPath(url) ? local.api : local.app),
    }),
    mail: createGateway({ local, shared, pickTarget: () => local.mail }),
  };
}
