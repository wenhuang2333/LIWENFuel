#!/usr/bin/env node
// Zero-dependency local static server for LIWENFuel Studio.
//
// The Studio is a static, local-only application. Serving it over localhost
// (instead of file://) gives the browser a normal origin for ES modules,
// fetch(), Web Crypto and file pickers.
//
// Usage: node tools/serve.mjs [--port 4173] [--root .]

import { createServer } from "node:http";
import { readFile, realpath, stat } from "node:fs/promises";
import { extname, resolve, sep } from "node:path";

function arg(name, fallback) {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback;
}

const port = Number.parseInt(arg("--port", "4173"), 10);
if (!Number.isInteger(port) || port < 0 || port > 65535) {
  console.error(`invalid --port: ${arg("--port", "4173")} (expected 0..65535)`);
  process.exit(2);
}
const root = resolve(arg("--root", "."));
let rootReal;
try {
  rootReal = await realpath(root);
} catch (err) {
  console.error(`invalid --root: ${root} (${err.message})`);
  process.exit(2);
}

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
  ".md": "text/markdown; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".ico": "image/x-icon",
};

function sendText(res, status, message, extraHeaders = {}) {
  res.writeHead(status, {
    "content-type": "text/plain; charset=utf-8",
    "x-content-type-options": "nosniff",
    ...extraHeaders,
  });
  res.end(message);
}

const server = createServer(async (req, res) => {
  const method = req.method ?? "GET";
  if (method !== "GET" && method !== "HEAD") {
    sendText(res, 405, "method not allowed", { allow: "GET, HEAD" });
    return;
  }
  let pathname;
  try {
    const url = new URL(req.url ?? "/", "http://localhost");
    pathname = decodeURIComponent(url.pathname);
  } catch {
    sendText(res, 400, "bad request");
    return;
  }
  if (pathname.includes("\0")) {
    sendText(res, 400, "bad request");
    return;
  }
  if (pathname.endsWith("/")) pathname += "index.html";
  const candidate = resolve(rootReal, "." + pathname);
  if (candidate !== rootReal && !candidate.startsWith(rootReal + sep)) {
    sendText(res, 403, "forbidden");
    return;
  }
  try {
    const targetReal = await realpath(candidate);
    if (targetReal !== rootReal && !targetReal.startsWith(rootReal + sep)) {
      sendText(res, 403, "forbidden");
      return;
    }
    const info = await stat(targetReal);
    if (!info.isFile()) {
      sendText(res, 404, "not found");
      return;
    }
    const body = await readFile(targetReal);
    res.writeHead(200, {
      "content-type": MIME[extname(targetReal).toLowerCase()] ?? "application/octet-stream",
      "content-length": body.length,
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    });
    res.end(method === "HEAD" ? undefined : body);
  } catch (err) {
    if (err?.code === "ENOENT" || err?.code === "ENOTDIR") {
      sendText(res, 404, "not found");
      return;
    }
    sendText(res, 500, "internal server error");
  }
});

server.on("error", (err) => {
  console.error(`server failed: ${err.message}`);
  process.exit(1);
});

server.listen(port, "127.0.0.1", () => {
  const addr = server.address();
  const actualPort = typeof addr === "object" && addr ? addr.port : port;
  console.log(`LIWENFuel Studio: http://127.0.0.1:${actualPort}/`);
  console.log(`root: ${rootReal}`);
});
