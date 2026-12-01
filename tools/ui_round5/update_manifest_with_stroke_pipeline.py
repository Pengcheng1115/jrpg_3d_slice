#!/usr/bin/env python3
"""Update Round 5 master license manifests with Item #8 stroke-order data & calligraphy maps."""

from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path

PROJECT_ROOT = Path(r"C:\Users\82362\.gemini\antigravity\scratch\jrpg_3d_slice")
DOCS_DIR = PROJECT_ROOT / "docs"
GODOT_ROOT = PROJECT_ROOT / "godot_project"
ARPHIC_PATH = GODOT_ROOT / "assets" / "fonts" / "round5_ui" / "HanziWriterData-ARPHICPL.txt"
CALLI_MANIFEST = GODOT_ROOT / "assets" / "ui_round5" / "skill_banners" / "calligraphy" / "calligraphy_manifest.json"
SHADER_PATH = GODOT_ROOT / "shaders" / "ui_brush_stroke_reveal.gdshader"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    json_path = DOCS_DIR / "round5_ui_assets_license_manifest.json"
    md_path = DOCS_DIR / "round5_ui_assets_manifest.md"

    master = json.loads(json_path.read_text(encoding="utf-8"))
    calli = json.loads(CALLI_MANIFEST.read_text(encoding="utf-8"))

    stroke_entry = {
        "id": "hanzi_stroke_order_data",
        "dataset": "hanzi-writer-data v2.0.1 (24 characters used across 8 skill banners)",
        "upstream_derivation": "Make Me a Hanzi (skishore/makemeahanzi) <- Arphic PL KaitiM GB / UKai",
        "official_source_urls": {
            "github": "https://github.com/chanind/hanzi-writer-data",
            "cdn_base": "https://cdn.jsdelivr.net/npm/hanzi-writer-data@2.0/",
            "license_url": "https://cdn.jsdelivr.net/npm/hanzi-writer-data@2.0/ARPHICPL.TXT",
        },
        "license_name": "Arphic Public License (ARPHICPL.TXT)",
        "license_note": "注：hanzi-writer JS 库本身为 MIT，但 hanzi-writer-data 字符笔顺数据集的 package.json 明确声明遵循 ARPHICPL.TXT（允许免费商用、复制、修改与随软件分发，需完整保留 ARPHICPL.TXT；独立项目文件不触发传染）。",
        "license_file": {
            "filename": "HanziWriterData-ARPHICPL.txt",
            "path": ARPHIC_PATH.as_posix(),
            "bytes": ARPHIC_PATH.stat().st_size,
            "sha256": sha256_file(ARPHIC_PATH),
        },
        "characters_verified": sorted("光冰击卫合圣寒愈斩星晨火焰疗破箭辉铁闪雷霆震风"),
        "shader_file": {
            "godot_res_path": "res://shaders/ui_brush_stroke_reveal.gdshader",
            "abs_path": SHADER_PATH.as_posix(),
            "bytes": SHADER_PATH.stat().st_size,
            "sha256": sha256_file(SHADER_PATH),
            "license": "Project-Original",
        },
        "generated_calligraphy_maps": list(calli["skills"].values()),
    }

    master["generated_at_utc"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    master["summary"]["calligraphy_stroke_maps_count"] = len(calli["skills"])
    master["item8_calligraphy_stroke_pipeline"] = stroke_entry
    json_path.write_text(json.dumps(master, indent=2, ensure_ascii=False), encoding="utf-8")

    # Update markdown manifest cleanly (replace section 四 if present or append)
    md_text = md_path.read_text(encoding="utf-8")
    marker = "\n## 四、第 8 条"
    if marker in md_text:
        md_text = md_text[: md_text.index(marker)].rstrip() + "\n"

    add_lines = [
        "",
        "## 四、第 8 条真·逐笔毛笔写出笔顺数据集与贴图（`res://assets/ui_round5/skill_banners/calligraphy/`）",
        "",
        "- **笔顺数据源**：`hanzi-writer-data@2.0.1`（`https://github.com/chanind/hanzi-writer-data`，衍生自 Make Me a Hanzi / Arphic PL），**实测核验协议为 `Arphic Public License (ARPHICPL.TXT)`**（注：`hanzi-writer` JS 代码库为 MIT，而 `hanzi-writer-data` 的 `package.json` 明确标注 `SEE LICENSE IN ARPHICPL.TXT`；已将原版许可证保存为 `godot_project/assets/fonts/round5_ui/HanziWriterData-ARPHICPL.txt`，允许打包分发且独立文件不传染）。",
        "- **底层字形**：`MaShanZheng-Regular.ttf`（`SIL OFL-1.1`），4x 超采样渲染后逐字→逐笔映射 `reveal_time`（R 通道）、内芯距边缘强度（G 通道）、字序（B 通道）、抗锯齿遮罩（A 通道），配套 Shader 为 `res://shaders/ui_brush_stroke_reveal.gdshader`。",
        "",
        "| 技能名称 | 文件名 | 尺寸 (px) | 各字笔画数 | 总笔画 | 字节数 | SHA-256（前 16 位） |",
        "|---|---|---:|---|---:|---:|---|",
    ]
    for s in calli["skills"].values():
        add_lines.append(
            f"| {s['skill_name']} | `{s['filename']}` | {s['width']}x{s['height']} | `{s['stroke_counts']}` | {s['total_strokes']} | {s['bytes']:,} | `{s['sha256'][:16]}...` |"
        )

    md_path.write_text(md_text + "\n".join(add_lines) + "\n", encoding="utf-8")
    print("Updated", json_path, "and", md_path)


if __name__ == "__main__":
    main()
