#!/usr/bin/env node
/**
 * Deterministic 60 FPS 1080p PaneShift product demo video renderer.
 * Drives headless Google Chrome via CDP (zero npm deps!) and pipes PNG frames straight into ffmpeg
 * to produce docs/demo/paneshift-demo.mp4, docs/demo/paneshift-demo.webm, and docs/demo/paneshift-demo-poster.png.
 */
import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const SCENE_HTML = path.join(__dirname, "demo", "demo-scene.html");
const ICON_PNG = path.join(ROOT, "docs", "assets", "icon.png");
const OUT_DIR = path.join(ROOT, "docs", "demo");
const OUT_MP4 = path.join(OUT_DIR, "paneshift-demo.mp4");
const OUT_WEBM = path.join(OUT_DIR, "paneshift-demo.webm");
const OUT_POSTER = path.join(OUT_DIR, "paneshift-demo-poster.png");

const WIDTH = 1920;
const HEIGHT = 1080;
const FPS = 60;
const DURATION_SEC = 20.0;
const TOTAL_FRAMES = Math.round(FPS * DURATION_SEC);
const POSTER_FRAME = Math.round(FPS * 10.95); // Peak golden metaball bridge zoom!
const DEBUG_PORT = 9333;

const CHROME_BIN = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

fs.mkdirSync(OUT_DIR, { recursive: true });

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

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
    await sleep(120);
  }
  throw new Error("Timed out waiting for Chrome DevTools Protocol");
}

class CDPClient {
  constructor(ws) {
    this.ws = ws;
    this.nextId = 1;
    this.pending = new Map();
    ws.addEventListener("message", (ev) => {
      const msg = JSON.parse(ev.data.toString());
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message));
        else resolve(msg.result);
      }
    });
  }
  send(method, params = {}) {
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }
}

async function main() {
  const tmpProfile = `/tmp/paneshift-demo-chrome-${process.pid}`;
  const chrome = spawn(CHROME_BIN, [
    "--headless=new",
    `--remote-debugging-port=${DEBUG_PORT}`,
    `--user-data-dir=${tmpProfile}`,
    `--window-size=${WIDTH},${HEIGHT}`,
    "--force-device-scale-factor=1",
    "--enable-webgl",
    "--ignore-gpu-blocklist",
    "--use-gl=angle",
    "--use-angle=metal",
    "--hide-scrollbars",
    "--no-first-run",
    "--no-default-browser-check",
    pathToFileURL(SCENE_HTML).href,
  ], { stdio: "ignore" });

  let ffmpeg;
  try {
    const wsUrl = await waitForCDP(DEBUG_PORT);
    const ws = new WebSocket(wsUrl);
    await new Promise((resolve, reject) => {
      ws.addEventListener("open", resolve, { once: true });
      ws.addEventListener("error", reject, { once: true });
    });

    const cdp = new CDPClient(ws);
    await cdp.send("Page.enable");
    await cdp.send("Runtime.enable");
    await cdp.send("Emulation.setDeviceMetricsOverride", {
      width: WIDTH,
      height: HEIGHT,
      deviceScaleFactor: 1,
      mobile: false,
    });

    // Wait briefly for initial load & inject PaneShift icon data URL
    await sleep(400);
    if (fs.existsSync(ICON_PNG)) {
      const b64 = fs.readFileSync(ICON_PNG).toString("base64");
      await cdp.send("Runtime.evaluate", {
        expression: `window.setAppIconDataURL("data:image/png;base64,${b64}")`,
      });
    }

    // Spawn ffmpeg reading PNG stream into crisp 60fps H.264 MP4
    ffmpeg = spawn("ffmpeg", [
      "-y",
      "-f", "image2pipe",
      "-vcodec", "png",
      "-r", String(FPS),
      "-i", "-",
      "-c:v", "libx264",
      "-preset", "slow",
      "-crf", "16",
      "-pix_fmt", "yuv420p",
      "-movflags", "+faststart",
      OUT_MP4,
    ], { stdio: ["pipe", "ignore", "pipe"] });

    let ffmpegErr = "";
    ffmpeg.stderr.on("data", (d) => { ffmpegErr += d.toString(); });

    const startTime = Date.now();
    for (let f = 0; f < TOTAL_FRAMES; f++) {
      const t = f / FPS;
      await cdp.send("Runtime.evaluate", {
        expression: `window.renderAtTime(${t.toFixed(6)});`,
      });
      const { data } = await cdp.send("Page.captureScreenshot", {
        format: "png",
        fromSurface: true,
      });
      const buf = Buffer.from(data, "base64");
      if (f === POSTER_FRAME) {
        fs.writeFileSync(OUT_POSTER, buf);
      }
      if (!ffmpeg.stdin.write(buf)) {
        await new Promise((r) => ffmpeg.stdin.once("drain", r));
      }
      if (f % 120 === 0 || f === TOTAL_FRAMES - 1) {
        const pct = Math.round(((f + 1) / TOTAL_FRAMES) * 100);
        const sec = ((Date.now() - startTime) / 1000).toFixed(1);
        console.log(`Rendered frame ${f + 1}/${TOTAL_FRAMES} (${pct}%) in ${sec}s`);
      }
    }

    ffmpeg.stdin.end();
    const mp4Code = await new Promise((resolve) => ffmpeg.on("close", resolve));
    if (mp4Code !== 0) {
      throw new Error(`ffmpeg MP4 failed (${mp4Code}): ${ffmpegErr.slice(-500)}`);
    }

    ws.close();
    console.log(`MP4 written: ${OUT_MP4} (${(fs.statSync(OUT_MP4).size / 1024 / 1024).toFixed(2)} MB)`);

    // Transcode web-optimized VP9 WebM for Wait Workshop <video> embeds
    console.log("Encoding web-optimized WebM...");
    const webmProc = spawn("ffmpeg", [
      "-y",
      "-i", OUT_MP4,
      "-c:v", "libvpx-vp9",
      "-crf", "28",
      "-b:v", "0",
      "-row-mt", "1",
      "-deadline", "good",
      "-cpu-used", "3",
      "-an",
      OUT_WEBM,
    ], { stdio: "ignore" });
    const webmCode = await new Promise((resolve) => webmProc.on("close", resolve));
    if (webmCode !== 0) throw new Error(`ffmpeg WebM failed (${webmCode})`);

    console.log(`WebM written: ${OUT_WEBM} (${(fs.statSync(OUT_WEBM).size / 1024 / 1024).toFixed(2)} MB)`);
    console.log(`Poster written: ${OUT_POSTER}`);
  } finally {
    chrome.kill("SIGKILL");
    fs.rmSync(tmpProfile, { recursive: true, force: true });
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
