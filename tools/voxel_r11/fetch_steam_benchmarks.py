#!/usr/bin/env python3
"""Fetch 4 official Steam Store screenshots per benchmark game (16 total) into
美术标杆/候选/ + manifest.json and compose a numbered 4x4 sheet 美术标杆/候选总览.png.

Strictly keeps all Steam benchmark files outside godot_project/.
"""

from __future__ import annotations

import datetime as dt
import json
import pathlib
import sys
import time
import urllib.error
import urllib.request
from typing import Any

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
BENCH_ROOT = ROOT / "美术标杆"
CANDIDATE_DIR = BENCH_ROOT / "候选"
MANIFEST_PATH = CANDIDATE_DIR / "manifest.json"
OVERVIEW_PATH = BENCH_ROOT / "候选总览.png"
FONT_REGULAR = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Regular.ttf"
FONT_MEDIUM = ROOT / "godot_project" / "assets" / "fonts" / "round5_ui" / "LXGWWenKaiGB-Medium.ttf"

GAMES: list[dict[str, str]] = [
    {
        "appid": "377840",
        "slug": "ff9",
        "name_zh": "最终幻想 IX",
        "name_en": "FINAL FANTASY IX",
        "focus_note": "3/4 俯视城镇构图、手绘暖色调质感与角色场景融入",
    },
    {
        "appid": "3014320",
        "slug": "octopath0",
        "name_zh": "歧路旅人 0",
        "name_en": "OCTOPATH TRAVELER 0",
        "focus_note": "HD-2D 微缩体素光影、点光源暖冷反差与前景虚化层次",
    },
    {
        "appid": "1850510",
        "slug": "triangle_strategy",
        "name_zh": "三角战略",
        "name_en": "TRIANGLE STRATEGY",
        "focus_note": "斜俯视高低差阶梯城邦、石砖/木构质感与清晰轮廓可读性",
    },
    {
        "appid": "2909400",
        "slug": "ff7_rebirth",
        "name_zh": "最终幻想 VII 重生",
        "name_en": "FINAL FANTASY VII REBIRTH",
        "focus_note": "宏大聚落空间纵深、天光空气感与冷暖明暗主次对比",
    },
]

SHOTS_PER_GAME = 4


def _load_font(size: int, prefer_medium: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    order = (FONT_MEDIUM, FONT_REGULAR) if prefer_medium else (FONT_REGULAR, FONT_MEDIUM)
    for path in order:
        if path.exists():
            try:
                return ImageFont.truetype(str(path), size=size)
            except Exception:
                pass
    return ImageFont.load_default()


def _http_get_bytes(url: str, retries: int = 3) -> bytes:
    last_err: Exception | None = None
    for attempt in range(retries):
        try:
            req = urllib.request.Request(
                url,
                headers={
                    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
                    "Accept": "application/json,image/*,*/*;q=0.8",
                },
            )
            with urllib.request.urlopen(req, timeout=30) as resp:
                return resp.read()
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_err = exc
            time.sleep(1.0 + attempt)
    raise RuntimeError(f"Failed to fetch {url}: {last_err}")


def fetch_app_screenshots(appid: str) -> dict[str, Any]:
    api_url = f"https://store.steampowered.com/api/appdetails?appids={appid}&l=english"
    raw = _http_get_bytes(api_url)
    payload = json.loads(raw.decode("utf-8"))
    app_entry = payload.get(appid, {})
    if not app_entry.get("success"):
        raise RuntimeError(f"Steam appdetails returned success=false for appid={appid}")
    data = app_entry.get("data", {})
    screenshots = data.get("screenshots", [])
    if len(screenshots) < SHOTS_PER_GAME:
        raise RuntimeError(f"Expected >= {SHOTS_PER_GAME} screenshots for {appid}, got {len(screenshots)}")
    return data


def _compose_overview(items: list[dict[str, Any]]) -> None:
    cols = SHOTS_PER_GAME
    rows = len(GAMES)
    tile_w = 640
    tile_h = 360
    margin_x = 40
    row_label_h = 44
    gap_x = 20
    gap_y = 22
    header_h = 128
    footer_h = 92

    canvas_w = margin_x * 2 + cols * tile_w + (cols - 1) * gap_x
    canvas_h = header_h + rows * (row_label_h + tile_h + gap_y) - gap_y + footer_h + 24

    canvas = Image.new("RGB", (canvas_w, canvas_h), (22, 25, 32))
    draw = ImageDraw.Draw(canvas)

    f_title = _load_font(42, prefer_medium=True)
    f_sub = _load_font(22)
    f_row = _load_font(25, prefer_medium=True)
    f_row_note = _load_font(20)
    f_badge = _load_font(26, prefer_medium=True)
    f_foot = _load_font(21)

    # Header
    draw.rectangle([0, 0, canvas_w, header_h - 6], fill=(31, 36, 46))
    draw.rectangle([0, header_h - 6, canvas_w, header_h - 2], fill=(215, 169, 74))
    draw.text((margin_x, 18), "晨风镇物语 · 外部参考标杆候选总览 (#01 ~ #16)", fill=(247, 238, 218), font=f_title)
    draw.text(
        (margin_x, 76),
        "来源：Steam 官方商店页面实机截图（仅作私人美术参考，严禁入库 godot_project/ 或作 AI 生图输入）",
        fill=(182, 208, 224),
        font=f_sub,
    )

    for r_idx, game in enumerate(GAMES):
        row_y = header_h + r_idx * (row_label_h + tile_h + gap_y)
        draw.rectangle([margin_x, row_y + 4, canvas_w - margin_x, row_y + row_label_h - 4], fill=(35, 42, 54))
        draw.rectangle([margin_x, row_y + 4, margin_x + 6, row_y + row_label_h - 4], fill=(215, 169, 74))
        row_title = f"{game['name_zh']} ({game['name_en']} · AppID {game['appid']})"
        draw.text((margin_x + 18, row_y + 9), row_title, fill=(246, 232, 198), font=f_row)
        note_text = f"重点观察：{game['focus_note']}"
        note_bbox = draw.textbbox((0, 0), note_text, font=f_row_note)
        note_w = note_bbox[2] - note_bbox[0]
        draw.text((canvas_w - margin_x - 16 - note_w, row_y + 12), note_text, fill=(168, 206, 216), font=f_row_note)

        row_items = [it for it in items if it["appid"] == game["appid"]]
        for c_idx, item in enumerate(row_items):
            x0 = margin_x + c_idx * (tile_w + gap_x)
            y0 = row_y + row_label_h
            local_path = ROOT / item["rel_path"]
            with Image.open(local_path) as im:
                rgb = im.convert("RGB")
                # Letterbox/fit cleanly to 16:9 tile without distortion
                src_w, src_h = rgb.size
                scale = min(tile_w / src_w, tile_h / src_h)
                nw = max(1, int(round(src_w * scale)))
                nh = max(1, int(round(src_h * scale)))
                resized = rgb.resize((nw, nh), Image.Resampling.LANCZOS)
                tile = Image.new("RGB", (tile_w, tile_h), (14, 16, 20))
                tile.paste(resized, ((tile_w - nw) // 2, (tile_h - nh) // 2))

            draw.rectangle([x0 - 2, y0 - 2, x0 + tile_w + 2, y0 + tile_h + 2], fill=(74, 84, 102))
            canvas.paste(tile, (x0, y0))

            # Crisp corner badge (#01 .. #16)
            badge_str = f"#{item['index']:02d}"
            bx0, by0 = x0 + 12, y0 + 12
            bx1, by1 = bx0 + 82, by0 + 40
            draw.rectangle([bx0, by0, bx1, by1], fill=(20, 22, 28), outline=(232, 186, 86), width=2)
            draw.text((bx0 + 14, by0 + 5), badge_str, fill=(252, 236, 184), font=f_badge)

            res_str = f"{item['width']}x{item['height']}"
            rb = draw.textbbox((0, 0), res_str, font=f_row_note)
            rw = rb[2] - rb[0]
            draw.rectangle([x0 + tile_w - rw - 24, y0 + tile_h - 34, x0 + tile_w - 8, y0 + tile_h - 8], fill=(16, 18, 22))
            draw.text((x0 + tile_w - rw - 16, y0 + tile_h - 32), res_str, fill=(210, 222, 232), font=f_row_note)

    fy0 = canvas_h - footer_h
    draw.rectangle([0, fy0, canvas_w, canvas_h], fill=(28, 33, 42))
    draw.rectangle([0, fy0, canvas_w, fy0 + 4], fill=(92, 212, 198))
    draw.text(
        (margin_x, fy0 + 16),
        "请 PengCheng 从 #01 ~ #16 中挑选 3~5 张作为正式外部标杆，并说明每张最想学的维度（光照层次 / 色彩关系 / 构图焦点 / 材质对比 / 景深氛围）。",
        fill=(235, 242, 236),
        font=f_foot,
    )
    draw.text(
        (margin_x, fy0 + 50),
        f"共收录 {len(items)} 张官方截图（4 款游戏 × 4 张） | 生成时间：{dt.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        fill=(170, 196, 210),
        font=f_foot,
    )

    OVERVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OVERVIEW_PATH, format="PNG")
    print(f"[STEAM-BENCH] Saved overview sheet: {OVERVIEW_PATH} ({canvas_w}x{canvas_h})")


def main() -> int:
    CANDIDATE_DIR.mkdir(parents=True, exist_ok=True)
    assert "godot_project" not in str(CANDIDATE_DIR).replace("\\", "/"), "Steam assets must NEVER enter godot_project!"

    manifest_items: list[dict[str, Any]] = []
    global_idx = 1

    for game in GAMES:
        appid = game["appid"]
        slug = game["slug"]
        print(f"[STEAM-BENCH] Fetching Steam appdetails for {appid} ({game['name_en']})...")
        app_data = fetch_app_screenshots(appid)
        screenshots = app_data.get("screenshots", [])[:SHOTS_PER_GAME]

        for local_i, ss in enumerate(screenshots, start=1):
            url = str(ss.get("path_full") or ss.get("path_thumbnail") or "").strip()
            if not url:
                raise RuntimeError(f"Empty screenshot URL for {appid} index {local_i}")
            # Preserve extension cleanly (.jpg / .png)
            url_no_q = url.split("?")[0]
            ext = pathlib.Path(url_no_q).suffix.lower()
            if ext not in (".jpg", ".jpeg", ".png", ".webp"):
                ext = ".jpg"
            fname = f"{global_idx:02d}_{appid}_{slug}_{local_i:02d}{ext}"
            out_file = CANDIDATE_DIR / fname

            img_bytes = _http_get_bytes(url)
            out_file.write_bytes(img_bytes)
            with Image.open(out_file) as im:
                w, h = im.size

            rel_path = out_file.relative_to(ROOT).as_posix()
            manifest_items.append(
                {
                    "index": global_idx,
                    "badge": f"#{global_idx:02d}",
                    "appid": appid,
                    "slug": slug,
                    "name_zh": game["name_zh"],
                    "name_en": app_data.get("name", game["name_en"]),
                    "steam_screenshot_id": ss.get("id"),
                    "path_full": url,
                    "local_file": fname,
                    "rel_path": rel_path,
                    "width": w,
                    "height": h,
                }
            )
            print(f"  [#{global_idx:02d}] {fname} ({w}x{h})")
            global_idx += 1

    manifest_payload = {
        "generated_at": dt.datetime.now().isoformat(timespec="seconds"),
        "source": "https://store.steampowered.com/api/appdetails?appids=<id>&l=english",
        "notice": "Private visual reference only. Never put into godot_project/ or use as AI image generation input.",
        "total_count": len(manifest_items),
        "games": GAMES,
        "screenshots": manifest_items,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest_payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[STEAM-BENCH] Wrote manifest: {MANIFEST_PATH}")

    _compose_overview(manifest_items)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
