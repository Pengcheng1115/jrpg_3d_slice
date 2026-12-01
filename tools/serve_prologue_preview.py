#!/usr/bin/env python3
"""Lightweight HTTP preview & WebSocket player console for 《晨风镇物语：断风之盟》 Act 0 Prologue."""

from __future__ import annotations

import argparse
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import mimetypes
import os
import re
from urllib.parse import unquote

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MEDIA_DIR = os.path.join(ROOT_DIR, "deliverables", "round8_prologue")
CG_DIR = os.path.join(ROOT_DIR, "godot_project", "assets", "cg", "prologue")

CG_ITEMS = [
    ("cg_p0_01_mia_charm.png", "CG 01 · 防风护符与蜜饼", "P0_S01 米娅面包铺"),
    ("cg_p0_02_wind_resonance.png", "CG 02 · 源初共鸣 · 晨风合击", "P0_S03 北门草坡战"),
    ("cg_p0_03_rock_bread_slime.png", "CG 03 · 坚果岩盐包一击必杀", "P0_S04 古磨坊大堂"),
    ("cg_p0_04_orpheus_mural.png", "CG 04 · 五管风琴古雕 Orph-...", "P0_S04 密室石壁"),
    ("cg_p0_05_federal_gauge.png", "CG 05 · 联邦爆表压力表 4-09", "P0_S05 齿轮大厅"),
    ("cg_p0_06_kai_lightning_ambush.png", "CG 06 · 竖井雷矢 · 北境游骑", "P0_S06 竖井铁桥"),
]


def build_html(ws_port: int) -> bytes:
    cg_cards = []
    for fname, title, scene in CG_ITEMS:
        cg_cards.append(
            f'<button class="cg-card" type="button" data-src="/cg/{fname}" data-title="{title}" data-scene="{scene}">'
            f'<div class="cg-thumb"><img src="/cg/{fname}" alt="{title}" loading="lazy"></div>'
            f'<div class="cg-meta"><span class="cg-title">{title}</span><span class="cg-scene">{scene}</span></div>'
            f'</button>'
        )
    cg_grid_html = "\n        ".join(cg_cards)

    html = f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>晨风镇物语 · 序章实机试玩台</title>
<style>
  :root {{
    --bg: #141210;
    --surface: #1D1916;
    --surface-elevated: #26201C;
    --border: rgba(243, 230, 202, 0.14);
    --border-strong: rgba(200, 155, 84, 0.45);
    --text: #F3E6CA;
    --text-muted: #B9AA92;
    --accent: #C89B54;
    --ok: #67B587;
    --warn: #D98A4E;
    --ui-font: "Inter", "Geist", -apple-system, BlinkMacSystemFont, "PingFang SC", "HarmonyOS Sans SC", "Hiragino Sans GB", "Microsoft YaHei UI", "Noto Sans SC", sans-serif;
    --serif-font: "Source Han Serif SC", "Noto Serif SC", Georgia, serif;
    --mono-font: "JetBrains Mono", "Cascadia Code", "Sarasa Mono SC", Consolas, monospace;
  }}
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{
    background: var(--bg);
    color: var(--text);
    font-family: var(--ui-font);
    line-height: 1.65;
    min-height: 100vh;
  }}
  .shell {{
    max-width: 1360px;
    margin: 0 auto;
    padding: 14px 20px 24px;
    display: flex;
    flex-direction: column;
    gap: 12px;
  }}
  .topbar {{
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    padding: 12px 16px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
  }}
  .brand {{
    display: flex;
    align-items: baseline;
    gap: 12px;
    flex-wrap: wrap;
  }}
  .brand h1 {{
    font-family: var(--serif-font);
    font-size: 20px;
    font-weight: 600;
    line-height: 1.3;
    letter-spacing: 0.02em;
    color: var(--text);
  }}
  .status-pill {{
    display: inline-flex;
    align-items: center;
    gap: 7px;
    padding: 3px 10px;
    border-radius: 999px;
    border: 1px solid var(--border);
    background: var(--surface-elevated);
    font-family: var(--mono-font);
    font-variant-numeric: tabular-nums;
    font-size: 12px;
    color: var(--text-muted);
  }}
  .status-dot {{
    width: 7px;
    height: 7px;
    border-radius: 50%;
    background: var(--warn);
  }}
  .status-dot.online {{
    background: var(--ok);
  }}
  .toolbar {{
    display: flex;
    align-items: center;
    gap: 8px;
    flex-wrap: wrap;
  }}
  .tab-group {{
    display: inline-flex;
    padding: 3px;
    background: var(--bg);
    border: 1px solid var(--border);
    border-radius: 6px;
    gap: 4px;
  }}
  .btn {{
    font-family: var(--ui-font);
    font-size: 13px;
    font-weight: 500;
    color: var(--text);
    background: var(--surface-elevated);
    border: 1px solid var(--border);
    border-radius: 6px;
    padding: 6px 12px;
    cursor: pointer;
    transition: border-color 0.15s ease, background 0.15s ease;
  }}
  .btn:hover {{
    border-color: var(--border-strong);
    background: #302924;
  }}
  .btn.active {{
    background: #352B1E;
    border-color: var(--accent);
    color: #FAF0DC;
  }}
  .btn.tab-btn {{
    border: none;
    background: transparent;
    padding: 5px 12px;
    color: var(--text-muted);
  }}
  .btn.tab-btn.active {{
    background: var(--surface-elevated);
    color: var(--text);
  }}
  .stage-wrap {{
    position: relative;
    width: 100%;
    max-width: 1280px;
    margin: 0 auto;
    aspect-ratio: 16 / 9;
    background: #0B0A09;
    border: 1px solid var(--border-strong);
    border-radius: 8px;
    overflow: hidden;
  }}
  #game-canvas {{
    display: block;
    width: 100%;
    height: 100%;
    outline: none;
    cursor: pointer;
  }}
  .focus-hint {{
    position: absolute;
    left: 14px;
    bottom: 12px;
    padding: 4px 10px;
    border-radius: 4px;
    background: rgba(20, 18, 16, 0.84);
    border: 1px solid var(--border);
    font-size: 12px;
    color: var(--text-muted);
    pointer-events: none;
    transition: opacity 0.2s ease;
  }}
  .focus-hint.hidden {{
    opacity: 0;
  }}
  .controls-strip {{
    max-width: 1280px;
    width: 100%;
    margin: 0 auto;
    padding: 10px 14px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    gap: 8px 18px;
    font-size: 13px;
    color: var(--text-muted);
  }}
  .controls-strip strong {{
    color: var(--text);
    font-weight: 500;
  }}
  .hidden-panel {{
    display: none !important;
  }}
  .archive-panel {{
    display: flex;
    flex-direction: column;
    gap: 16px;
  }}
  .video-card {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 14px;
  }}
  .video-card h2, .gallery-head {{
    font-family: var(--serif-font);
    font-size: 16px;
    font-weight: 600;
    line-height: 1.35;
    margin-bottom: 10px;
    color: var(--text);
  }}
  .video-card video {{
    width: 100%;
    max-height: 68vh;
    border-radius: 6px;
    background: #000;
    border: 1px solid var(--border);
  }}
  .cg-grid {{
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
    gap: 12px;
  }}
  .cg-card {{
    text-align: left;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    overflow: hidden;
    cursor: pointer;
    padding: 0;
    transition: border-color 0.15s ease;
  }}
  .cg-card:hover {{
    border-color: var(--accent);
  }}
  .cg-thumb {{
    aspect-ratio: 16 / 9;
    background: #0E0C0A;
    overflow: hidden;
  }}
  .cg-thumb img {{
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
  }}
  .cg-meta {{
    padding: 10px 12px;
    display: flex;
    flex-direction: column;
    gap: 2px;
  }}
  .cg-title {{
    font-size: 14px;
    font-weight: 500;
    color: var(--text);
  }}
  .cg-scene {{
    font-size: 12px;
    color: var(--text-muted);
  }}
  .lightbox {{
    position: fixed;
    inset: 0;
    background: rgba(12, 10, 9, 0.92);
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 12px;
    padding: 24px;
    z-index: 40;
  }}
  .lightbox img {{
    max-width: 92vw;
    max-height: 82vh;
    border: 1px solid var(--border-strong);
    border-radius: 6px;
  }}
  .lightbox-caption {{
    font-size: 14px;
    color: var(--text);
  }}
</style>
</head>
<body>
<div class="shell">
  <header class="topbar">
    <div class="brand">
      <h1>《晨风镇物语：断风之盟》序章实机试玩台</h1>
      <span class="status-pill"><span id="ws-dot" class="status-dot"></span><span id="ws-status">连接 Godot 4.7.2 中…</span><span id="fps-readout">0 FPS</span></span>
    </div>
    <div class="toolbar">
      <div class="tab-group" role="tablist">
        <button id="tab-live" class="btn tab-btn active" type="button">实机实时游玩</button>
        <button id="tab-archive" class="btn tab-btn" type="button">69.5秒全流程录像与2K画廊</button>
      </div>
      <button id="audio-btn" class="btn" type="button">开启实机音频</button>
      <button id="reset-btn" class="btn" type="button">回到标题重开</button>
    </div>
  </header>

  <section id="panel-live">
    <div class="stage-wrap">
      <canvas id="game-canvas" width="1280" height="720" tabindex="0"></canvas>
      <div id="focus-hint" class="focus-hint">点击画面聚焦键盘并开启实时配乐与音效</div>
    </div>
    <footer class="controls-strip">
      <div><strong>操作按键：</strong>WASD / 方向键移动 · Shift 奔跑 · E / 空格 / 左键 交互推进与选择 · Tab 隐藏/显示 CG 文本框 · M 音量面板</div>
      <div><strong>原生高帧率窗：</strong>双击项目根目录 <code>启动序章游戏.bat</code> 可启动原生 1080p 160+ FPS 独立窗口</div>
    </footer>
  </section>

  <section id="panel-archive" class="archive-panel hidden-panel">
    <div class="video-card">
      <h2>序章 P0_S01～P0_S06 全流程实机录像（1080p / 69.5 秒 / 含配乐音效）</h2>
      <video controls preload="metadata" src="/media/prologue_full_run_video.mp4"></video>
    </div>
    <div>
      <div class="gallery-head">序章 6 张 2K 事件 CG（2560×1440，点击看原图）</div>
      <div class="cg-grid">
        {cg_grid_html}
      </div>
    </div>
  </section>
</div>

<div id="lightbox" class="lightbox hidden-panel">
  <img id="lightbox-img" src="" alt="">
  <div id="lightbox-caption" class="lightbox-caption"></div>
  <button id="lightbox-close" class="btn" type="button">关闭大图 (Esc)</button>
</div>

<script>
(() => {{
  const WS_URL = "ws://127.0.0.1:{ws_port}";
  const canvas = document.getElementById("game-canvas");
  const ctx = canvas.getContext("2d");
  const wsDot = document.getElementById("ws-dot");
  const wsStatus = document.getElementById("ws-status");
  const fpsReadout = document.getElementById("fps-readout");
  const focusHint = document.getElementById("focus-hint");
  const audioBtn = document.getElementById("audio-btn");
  const resetBtn = document.getElementById("reset-btn");
  const tabLive = document.getElementById("tab-live");
  const tabArchive = document.getElementById("tab-archive");
  const panelLive = document.getElementById("panel-live");
  const panelArchive = document.getElementById("panel-archive");
  const lightbox = document.getElementById("lightbox");
  const lightboxImg = document.getElementById("lightbox-img");
  const lightboxCaption = document.getElementById("lightbox-caption");
  const lightboxClose = document.getElementById("lightbox-close");

  let ws = null;
  let audioCtx = null;
  let audioEnabled = false;
  let nextAudioTime = 0;
  let decodingFrame = false;
  let pendingJpg = null;
  let frameCounter = 0;
  let lastFpsStamp = performance.now();

  function enableAudio() {{
    if (!audioCtx) {{
      const Ctor = window.AudioContext || window.webkitAudioContext;
      if (Ctor) audioCtx = new Ctor();
    }}
    if (audioCtx && audioCtx.state === "suspended") {{
      audioCtx.resume().catch(() => {{}});
    }}
    audioEnabled = true;
    audioBtn.textContent = "音频已开启";
    audioBtn.classList.add("active");
  }}

  audioBtn.addEventListener("click", () => {{
    if (!audioEnabled) {{
      enableAudio();
    }} else {{
      audioEnabled = false;
      audioBtn.textContent = "音频已静音";
      audioBtn.classList.remove("active");
    }}
  }});

  function sendJson(obj) {{
    if (ws && ws.readyState === WebSocket.OPEN) {{
      ws.send(JSON.stringify(obj));
    }}
  }}

  resetBtn.addEventListener("click", () => {{
    sendJson({{ t: "reset" }});
    canvas.focus();
  }});

  tabLive.addEventListener("click", () => {{
    tabLive.classList.add("active");
    tabArchive.classList.remove("active");
    panelLive.classList.remove("hidden-panel");
    panelArchive.classList.add("hidden-panel");
    canvas.focus();
  }});

  tabArchive.addEventListener("click", () => {{
    tabArchive.classList.add("active");
    tabLive.classList.remove("active");
    panelArchive.classList.remove("hidden-panel");
    panelLive.classList.add("hidden-panel");
    sendJson({{ t: "blur" }});
  }});

  function renderLatestFrame() {{
    if (decodingFrame || !pendingJpg) return;
    const payload = pendingJpg;
    pendingJpg = null;
    decodingFrame = true;
    createImageBitmap(new Blob([payload], {{ type: "image/jpeg" }}))
      .then((bmp) => {{
        ctx.drawImage(bmp, 0, 0, canvas.width, canvas.height);
        bmp.close();
        frameCounter += 1;
        const now = performance.now();
        if (now - lastFpsStamp >= 1000) {{
          const fps = Math.round((frameCounter * 1000) / (now - lastFpsStamp));
          fpsReadout.textContent = fps + " FPS";
          frameCounter = 0;
          lastFpsStamp = now;
        }}
      }})
      .catch(() => {{}})
      .finally(() => {{
        decodingFrame = false;
        if (pendingJpg) renderLatestFrame();
      }});
  }}

  function playPcmPacket(buf) {{
    if (!audioEnabled || !audioCtx || audioCtx.state !== "running") return;
    const view = new DataView(buf);
    const sampleRate = view.getUint32(1, true);
    const frames = Math.floor((buf.byteLength - 5) / 4);
    if (frames <= 0 || sampleRate < 8000) return;

    const abuf = audioCtx.createBuffer(2, frames, sampleRate);
    const chL = abuf.getChannelData(0);
    const chR = abuf.getChannelData(1);
    let off = 5;
    for (let i = 0; i < frames; i += 1) {{
      chL[i] = view.getInt16(off, true) / 32768.0;
      chR[i] = view.getInt16(off + 2, true) / 32768.0;
      off += 4;
    }}
    const src = audioCtx.createBufferSource();
    src.buffer = abuf;
    src.connect(audioCtx.destination);
    const now = audioCtx.currentTime;
    if (nextAudioTime < now + 0.015 || nextAudioTime - now > 0.35) {{
      nextAudioTime = now + 0.05;
    }}
    src.start(nextAudioTime);
    nextAudioTime += abuf.duration;
  }}

  function connectWs() {{
    ws = new WebSocket(WS_URL);
    ws.binaryType = "arraybuffer";
    ws.onopen = () => {{
      wsDot.classList.add("online");
      wsStatus.textContent = "Godot 4.7.2 实机运行中";
    }};
    ws.onclose = () => {{
      wsDot.classList.remove("online");
      wsStatus.textContent = "连接断开，重连中…";
      setTimeout(connectWs, 1200);
    }};
    ws.onerror = () => {{
      wsDot.classList.remove("online");
    }};
    ws.onmessage = (ev) => {{
      if (!(ev.data instanceof ArrayBuffer) || ev.data.byteLength < 2) return;
      const tag = new Uint8Array(ev.data, 0, 1)[0];
      if (tag === 1) {{
        pendingJpg = ev.data.slice(1);
        renderLatestFrame();
      }} else if (tag === 2) {{
        playPcmPacket(ev.data);
      }}
    }};
  }}

  function normPos(ev) {{
    const r = canvas.getBoundingClientRect();
    return {{
      nx: Math.max(0, Math.min(1, (ev.clientX - r.left) / Math.max(1, r.width))),
      ny: Math.max(0, Math.min(1, (ev.clientY - r.top) / Math.max(1, r.height))),
    }};
  }}

  canvas.addEventListener("mousemove", (ev) => {{
    const p = normPos(ev);
    sendJson({{ t: "mouse_move", nx: p.nx, ny: p.ny }});
  }});
  canvas.addEventListener("mousedown", (ev) => {{
    canvas.focus();
    enableAudio();
    focusHint.classList.add("hidden");
    const p = normPos(ev);
    sendJson({{ t: "mouse_btn", nx: p.nx, ny: p.ny, btn: ev.button === 2 ? 2 : (ev.button === 1 ? 3 : 1), down: true }});
  }});
  window.addEventListener("mouseup", (ev) => {{
    if (panelLive.classList.contains("hidden-panel")) return;
    const p = normPos(ev);
    sendJson({{ t: "mouse_btn", nx: p.nx, ny: p.ny, btn: ev.button === 2 ? 2 : (ev.button === 1 ? 3 : 1), down: false }});
  }});
  canvas.addEventListener("contextmenu", (ev) => ev.preventDefault());
  canvas.addEventListener("wheel", (ev) => {{
    ev.preventDefault();
    const p = normPos(ev);
    sendJson({{ t: "wheel", nx: p.nx, ny: p.ny, dy: ev.deltaY }});
  }}, {{ passive: false }});

  const CAPTURED_CODES = new Set([
    "KeyW", "KeyA", "KeyS", "KeyD", "KeyE", "KeyM",
    "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight",
    "Space", "Enter", "NumpadEnter", "Tab", "Escape",
    "ShiftLeft", "ShiftRight",
    "Digit1", "Digit2", "Digit3", "Digit4", "Digit5", "Digit6", "Digit7", "Digit8", "Digit9",
  ]);
  window.addEventListener("keydown", (ev) => {{
    if (!lightbox.classList.contains("hidden-panel") && ev.code === "Escape") {{
      lightbox.classList.add("hidden-panel");
      return;
    }}
    if (panelLive.classList.contains("hidden-panel")) return;
    if (document.activeElement !== canvas && ev.code !== "Tab") return;
    if (CAPTURED_CODES.has(ev.code)) {{
      ev.preventDefault();
      enableAudio();
      focusHint.classList.add("hidden");
      if (!ev.repeat) sendJson({{ t: "key", code: ev.code, down: true }});
    }}
  }});
  window.addEventListener("keyup", (ev) => {{
    if (CAPTURED_CODES.has(ev.code)) {{
      sendJson({{ t: "key", code: ev.code, down: false }});
    }}
  }});
  window.addEventListener("blur", () => sendJson({{ t: "blur" }}));

  document.querySelectorAll(".cg-card").forEach((card) => {{
    card.addEventListener("click", () => {{
      lightboxImg.src = card.dataset.src;
      lightboxCaption.textContent = card.dataset.title + " · " + card.dataset.scene;
      lightbox.classList.remove("hidden-panel");
    }});
  }});
  lightboxClose.addEventListener("click", () => lightbox.classList.add("hidden-panel"));
  lightbox.addEventListener("click", (ev) => {{
    if (ev.target === lightbox) lightbox.classList.add("hidden-panel");
  }});

  connectWs();
}})();
</script>
</body>
</html>
"""
    return html.encode("utf-8")


class PreviewHandler(BaseHTTPRequestHandler):
    ws_port = 8879

    def log_message(self, format: str, *args) -> None:
        return

    def _serve_file(self, base_dir: str, rel_name: str) -> None:
        safe_name = os.path.basename(unquote(rel_name))
        target = os.path.join(base_dir, safe_name)
        if not os.path.isfile(target):
            self.send_error(HTTPStatus.NOT_FOUND, "File not found")
            return
        size = os.path.getsize(target)
        ctype = mimetypes.guess_type(target)[0] or "application/octet-stream"
        rng = self.headers.get("Range")
        if rng:
            m = re.match(r"bytes=(\d+)-(\d*)", rng.strip())
            if m:
                start = int(m.group(1))
                end = int(m.group(2)) if m.group(2) else size - 1
                end = min(end, size - 1)
                if start <= end < size:
                    length = end - start + 1
                    self.send_response(HTTPStatus.PARTIAL_CONTENT)
                    self.send_header("Content-Type", ctype)
                    self.send_header("Accept-Ranges", "bytes")
                    self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
                    self.send_header("Content-Length", str(length))
                    self.end_headers()
                    with open(target, "rb") as f:
                        f.seek(start)
                        remaining = length
                        while remaining > 0:
                            chunk = f.read(min(65536, remaining))
                            if not chunk:
                                break
                            self.wfile.write(chunk)
                            remaining -= len(chunk)
                    return

        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", ctype)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(size))
        self.end_headers()
        with open(target, "rb") as f:
            while True:
                chunk = f.read(65536)
                if not chunk:
                    break
                self.wfile.write(chunk)

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if path in ("/", "/index.html"):
            body = build_html(self.ws_port)
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        elif path.startswith("/media/"):
            self._serve_file(MEDIA_DIR, path[len("/media/"):])
        elif path.startswith("/cg/"):
            self._serve_file(CG_DIR, path[len("/cg/"):])
        else:
            self.send_error(HTTPStatus.NOT_FOUND, "Not found")


def main() -> None:
    parser = argparse.ArgumentParser(description="Prologue Live Browser Preview Server")
    parser.add_argument("--port", type=int, default=8878)
    parser.add_argument("--ws-port", type=int, default=8879)
    args = parser.parse_args()
    PreviewHandler.ws_port = args.ws_port
    server = ThreadingHTTPServer(("127.0.0.1", args.port), PreviewHandler)
    print(f"[PreviewServer] Serving http://127.0.0.1:{args.port}/ (WS ws://127.0.0.1:{args.ws_port})", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
