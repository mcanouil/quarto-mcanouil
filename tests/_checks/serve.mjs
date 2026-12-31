/**
 * mcanouil - static file server for the check hooks
 * Serves a folder over HTTP on 127.0.0.1, on a free port. Quarto does not
 * support a render read from file://: the browser then blocks its module
 * scripts, such as quarto.js, and a check reads a page whose scripts never ran.
 *
 * Usage as a command: node serve.mjs <root>
 * It prints the port, and serves until it is stopped.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { createReadStream, statSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const TYPES = {
  ".css": "text/css",
  ".gif": "image/gif",
  ".html": "text/html; charset=utf-8",
  ".jpg": "image/jpeg",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json",
  ".mjs": "text/javascript; charset=utf-8",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".woff": "font/woff",
  ".woff2": "font/woff2",
};

// The file of a request inside the root, or null.
const fileOf = (root, url) => {
  try {
    const file = join(root, decodeURIComponent(new URL(url, "http://localhost").pathname));
    return file.startsWith(root + sep) && statSync(file).isFile() ? file : null;
  } catch {
    return null;
  }
};

// Serve a folder, and answer the address of a file in it. The server does not
// keep the process alive.
export const serve = async (folder) => {
  const root = resolve(folder);
  const server = createServer((request, response) => {
    const file = fileOf(root, request.url);
    if (file === null) {
      response.writeHead(404).end();
      return;
    }
    response.writeHead(200, { "content-type": TYPES[extname(file).toLowerCase()] || "application/octet-stream" });
    createReadStream(file).pipe(response);
  });
  await new Promise((done) => server.listen(0, "127.0.0.1", done));
  server.unref();
  const { port } = server.address();
  const urlOf = (file) =>
    `http://127.0.0.1:${port}/${relative(root, resolve(file)).split(sep).map(encodeURIComponent).join("/")}`;
  return { server, port, urlOf };
};

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const { server, port } = await serve(process.argv[2] || ".");
  server.ref();
  console.log(port);
}
