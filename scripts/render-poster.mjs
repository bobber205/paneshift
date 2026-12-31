#!/usr/bin/env node
/**
 * Renders the crisp 1920x1080 social/share 30-second-read poster (docs/demo/paneshift-poster.png)
 * using headless Chrome + CDP (zero npm deps).
 */
import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const POSTER_HTML = path.join(__dirname, "demo", "poster.html");
const ICON_PNG = path.join(ROOT, "docs", "assets", "icon.png");
const HERO_PNG = path.join(ROOT, "docs", "demo", "paneshift-demo-poster.png");
const OUT_POSTER = path.join(ROOT, "docs", "demo", "paneshift-poster.png");
const CHROME_BIN = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const DEBUG_PORT = 9335;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitForCDP(port, timeoutMs = 15000) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/json/list`);
      if (res.ok) {
        const targets = await res.json();
        const page = targets.find((t) => t.type === "page" && t.webSocketDebuggerUrl);
        if (page) return page.webSocketDebuggerUrl;
      }
    } catch {}
    await sleep(100);
  }
  throw new Error("Timed out waiting for Chrome CDP");
}

async function main() {
  const tmpProfile = `/tmp/paneshift-poster-chrome-${process.pid}`;
  const chrome = spawn(CHROME_BIN, [
    "--headless=new",
    `--remote-debugging-port=${DEBUG_PORT}`,
    `--user-data-dir=${tmpProfile}`,
    "--window-size=1920,1080",
    "--force-device-scale-factor=1",
    "--hide-scrollbars",
    "--no-first-run",
    pathToFileURL(POSTER_HTML).href,
  ], { stdio: "ignore" });

  try {
    const wsUrl = await waitForCDP(DEBUG_PORT);
    const ws = new WebSocket(wsUrl);
    await new Promise((resolve, reject) => {
      ws.addEventListener("open", resolve, { once: true });
      ws.addEventListener("error", reject, { once: true });
    });

    let nextId = 1;
    const pending = new Map();
    ws.addEventListener("message", (ev) => {
      const msg = JSON.parse(ev.data.toString());
      if (msg.id && pending.has(msg.id)) {
        const { resolve, reject } = pending.get(msg.id);
        pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message));
        else resolve(msg.result);
      }
    });
    const send = (method, params = {}) => new Promise((resolve, reject) => {
      const id = nextId++;
      pending.set(id, { resolve, reject });
      ws.send(JSON.stringify({ id, method, params }));
    });

    await send("Page.enable");
    await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", {
      width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false,
    });
    await sleep(300);

    const iconData = `data:image/png;base64,${fs.readFileSync(ICON_PNG).toString("base64")}`;
    const heroData = `data:image/png;base64,${fs.readFileSync(HERO_PNG).toString("base64")}`;
    await send("Runtime.evaluate", {
      expression: `window.setAssets(${JSON.stringify(iconData)}, ${JSON.stringify(heroData)})`,
    });
    await sleep(250);

    const { data } = await send("Page.captureScreenshot", { format: "png", fromSurface: true });
    fs.writeFileSync(OUT_POSTER, Buffer.from(data, "base64"));
    ws.close();
    console.log(`Social poster written: ${OUT_POSTER} (${(fs.statSync(OUT_POSTER).size / 1024).toFixed(0)} KB)`);
  } finally {
    chrome.kill("SIGKILL");
    await sleep(150);
    try { fs.rmSync(tmpProfile, { recursive: true, force: true }); } catch {}
  }
}

main().catch((err) => { console.error(err); process.exit(1); });
