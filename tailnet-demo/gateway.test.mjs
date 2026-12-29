import assert from "node:assert/strict";
import { once } from "node:events";
import http from "node:http";
import net from "node:net";
import { after, before, beforeEach, test } from "node:test";
import { createGateways } from "./gateway.mjs";

const shared = { app: "https://demo.example", mail: "https://demo.example:8444" };
const servers = [];
let local;
let gateway;
let answer;
let seen;

async function listen(server) {
  servers.push(server);
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  return `http://127.0.0.1:${server.address().port}`;
}

function fakeServer(name) {
  const server = http.createServer(async (req, res) => {
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    seen = { name, method: req.method, url: req.url, headers: req.headers, body: Buffer.concat(chunks) };
    res.writeHead(answer.status ?? 200, answer.headers);
    res.end(answer.body);
  });
  server.on("upgrade", (req, socket) => {
    seen = { name, headers: req.headers };
    socket.write("HTTP/1.1 101 Switching Protocols\r\nupgrade: websocket\r\nconnection: Upgrade\r\n\r\n");
    socket.on("data", (data) => socket.write(`echo ${data}`));
    socket.on("end", () => socket.end());
  });
  return server;
}

before(async () => {
  local = {
    app: await listen(fakeServer("app")),
    api: await listen(fakeServer("api")),
    mail: await listen(fakeServer("mail")),
  };
  const gateways = createGateways({ local, shared });
  gateway = { app: await listen(gateways.app), mail: await listen(gateways.mail) };
});

beforeEach(() => {
  answer = { headers: { "content-type": "text/plain" }, body: "ok" };
});

after(() => {
  for (const server of servers) {
    server.closeAllConnections();
    server.close();
  }
});

test("sends pages to the app and API paths to the API", async () => {
  await fetch(`${gateway.app}/app/home`);
  assert.equal(seen.name, "app");
  await fetch(`${gateway.app}/rest/v1/users`);
  assert.equal(seen.name, "api");
  await fetch(`${gateway.mail}/rest/v1/users`);
  assert.equal(seen.name, "mail");
});

test("gives the browser shared addresses, with the right length", async () => {
  answer = {
    headers: { "content-type": "text/javascript" },
    body: `const api = "${local.api}"; const tick = "✓";`,
  };
  const response = await fetch(`${gateway.app}/config.ts`);
  const body = await response.text();
  assert.equal(body, `const api = "${shared.app}"; const tick = "✓";`);
  assert.equal(Number(response.headers.get("content-length")), Buffer.byteLength(body));
});

test("gives the servers local addresses", async () => {
  await fetch(`${gateway.app}/auth/v1/otp?redirect_to=${encodeURIComponent(`${shared.app}/app`)}`, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      origin: shared.app,
      "x-forwarded-host": "demo.example",
      "tailscale-user-login": "someone@cyf.test",
    },
    body: JSON.stringify({ next: `${shared.app}/app` }),
  });
  assert.equal(seen.url, `/auth/v1/otp?redirect_to=${encodeURIComponent(`${local.app}/app`)}`);
  assert.equal(seen.headers.origin, local.app);
  assert.equal(seen.headers.host, new URL(local.api).host);
  assert.equal(seen.headers["x-forwarded-host"], undefined);
  assert.equal(seen.headers["tailscale-user-login"], undefined);
  assert.deepEqual(JSON.parse(seen.body), { next: `${local.app}/app` });
});

test("keeps another site's origin, so the servers can still refuse it", async () => {
  await fetch(`${gateway.app}/rest/v1/users`, { headers: { origin: "https://elsewhere.example" } });
  assert.equal(seen.headers.origin, "https://elsewhere.example");
});

test("returns redirects to the shared address", async () => {
  answer = { status: 303, headers: { location: `${local.app}/#access_token=abc` }, body: "" };
  const response = await fetch(`${gateway.app}/auth/v1/verify`, { redirect: "manual" });
  assert.equal(response.status, 303);
  assert.equal(response.headers.get("location"), `${shared.app}/#access_token=abc`);
});

test("passes files through unchanged in both directions", async () => {
  const bytes = Buffer.from([0, 255, 254, 128, 10, 13]);
  answer = { headers: { "content-type": "image/png" }, body: bytes };
  const response = await fetch(`${gateway.app}/storage/v1/object/a.png`, {
    method: "POST",
    headers: { "content-type": "image/png" },
    body: bytes,
  });
  assert.deepEqual(Buffer.from(await response.arrayBuffer()), bytes);
  assert.deepEqual(seen.body, bytes);
});

test("relays an unchanged page without a body", async () => {
  answer = { status: 304, headers: { "content-type": "text/html", etag: "a" }, body: undefined };
  const response = await fetch(`${gateway.app}/`);
  assert.equal(response.status, 304);
});

test("fetches the current page, so a browser never keeps an old translation", async () => {
  await fetch(`${gateway.app}/config.ts`, {
    headers: { "if-none-match": '"a"', "if-modified-since": "Tue, 29 Dec 2026 21:00:00 GMT" },
  });
  assert.equal(seen.headers["if-none-match"], undefined);
  assert.equal(seen.headers["if-modified-since"], undefined);
});

test("relays a live connection", async () => {
  const socket = net.connect(new URL(gateway.app).port, "127.0.0.1");
  await once(socket, "connect");
  socket.write(
    `GET /?token=abc HTTP/1.1\r\nhost: demo.example\r\norigin: ${shared.app}\r\nconnection: Upgrade\r\nupgrade: websocket\r\n\r\n`,
  );
  const [handshake] = await once(socket, "data");
  assert.match(String(handshake), /^HTTP\/1\.1 101 /);
  assert.equal(seen.headers.origin, local.app);
  socket.write("ping");
  const [reply] = await once(socket, "data");
  assert.equal(String(reply), "echo ping");
  socket.destroy();
});

test("says what to run when monoco is not started", async () => {
  const [stopped] = [http.createServer()];
  const address = await listen(stopped);
  stopped.close();
  await once(stopped, "close");
  const { app } = createGateways({ local: { ...local, app: address }, shared });
  const response = await fetch(await listen(app));
  assert.equal(response.status, 502);
  assert.match(await response.text(), /monoco start/);
});
