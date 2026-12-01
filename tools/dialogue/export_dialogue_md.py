#!/usr/bin/env python3
"""Export game-ready dialogue tree JSON files into readable Markdown scripts."""

from __future__ import annotations

import argparse
import json
import pathlib
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data" / "dialogue"
DOCS_DIR = ROOT / "docs"

ALL_ACT_PAIRS = [
    ("act0", DATA_DIR / "act0_prologue.json", DOCS_DIR / "script_act0_prologue.md"),
    ("act1", DATA_DIR / "act1_chapter1.json", DOCS_DIR / "script_act1_chapter1.md"),
    ("act2", DATA_DIR / "act2_chapter2.json", DOCS_DIR / "script_act2_chapter2.md"),
    ("act3", DATA_DIR / "act3_chapter3.json", DOCS_DIR / "script_act3_chapter3.md"),
    ("act4", DATA_DIR / "act4_chapter4.json", DOCS_DIR / "script_act4_chapter4.md"),
    ("act5", DATA_DIR / "act5_chapter5.json", DOCS_DIR / "script_act5_chapter5.md"),
    ("act6", DATA_DIR / "act6_chapter6.json", DOCS_DIR / "script_act6_chapter6.md"),
    ("act7", DATA_DIR / "act7_ending.json", DOCS_DIR / "script_act7_ending.md"),
]


def render_act_markdown(data: dict[str, Any]) -> str:
    act_title = data.get("act_title", data.get("act_id", "未命名幕次"))
    scenes = data.get("scenes", [])
    total_lines = sum(
        1 for sc in scenes for n in sc.get("nodes", []) if n.get("type") == "line"
    )
    total_choices = sum(
        1 for sc in scenes for n in sc.get("nodes", []) if n.get("type") == "choice"
    )
    total_nodes = sum(len(sc.get("nodes", [])) for sc in scenes)

    out: list[str] = [
        f"# {act_title} — 完整可读剧本",
        "",
        f"> 数据源：`data/dialogue/{data.get('act_id', '')}.json`",
        f"> 统计：共 `{len(scenes)}` 场 | 总节点 `{total_nodes}` 个 | 角色台词 `{total_lines}` 句 | 玩家选择支 `{total_choices}` 处",
        "",
    ]

    for sc in scenes:
        sid = sc.get("scene_id", "")
        stitle = sc.get("scene_title", "")
        loc = sc.get("location", "")
        trig = sc.get("trigger", "")
        nodes = sc.get("nodes", [])

        out.append("---")
        out.append("")
        out.append(f"## [{sid}] {stitle}")
        out.append("")
        out.append(f"- **地点**：{loc}")
        out.append(f"- **触发方式**：{trig}")
        out.append("")

        for idx, node in enumerate(nodes):
            nid = node.get("id", "")
            ntype = node.get("type", "line")
            sname = node.get("speaker_name", node.get("speaker_id", ""))
            elabel = node.get("expr_label", "")
            fb = node.get("fallback_expr_idx", 0)
            text = node.get("text", "")
            cond = node.get("condition", "always")
            next_id = node.get("next_id", "")
            next_in_seq = nodes[idx + 1].get("id", "") if idx + 1 < len(nodes) else "END_SCENE"
            cond_tag = "" if cond in ("always", "") else f" *(条件: `{cond}`)*"
            jump_tag = ""
            if ntype != "choice" and next_id and next_id != next_in_seq:
                jump_tag = f" *(-> `{next_id}`)*"

            if ntype == "stage":
                out.append(f"> **[舞台 · `{nid}`]** {text}{cond_tag}{jump_tag}")
                out.append("")
            elif ntype == "battle_trigger":
                out.append(f"> **[战斗触发 · `{nid}`]** {text}{cond_tag}{jump_tag}")
                out.append("")
            elif ntype == "awaken_trigger":
                out.append(f"> **[风印觉醒 · `{nid}`]** {text}{cond_tag}{jump_tag}")
                out.append("")
            elif ntype == "choice":
                out.append(
                    f"> **[选项分支 · `{nid}`]** {sname}（{elabel}）：{text}{cond_tag}"
                )
                for ch in node.get("choices", []):
                    out.append(
                        f"> - 选项：**{ch.get('label', '')}** -> `{ch.get('next_id', '')}`"
                        f"（标记：`{ch.get('set_flag', '')}`）"
                    )
                out.append("")
            else:
                legacy = " `[切片原台词锁定]`" if node.get("legacy_verbatim") else ""
                char_len = len(text)
                out.append(
                    f"- **{sname}** `[{elabel} | 回退:{fb}]` `{nid}`{legacy}（{char_len} 字）："
                    f"「{text}」{cond_tag}{jump_tag}"
                )
        out.append("")

    return "\n".join(out).rstrip() + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Export dialogue JSON to Markdown scripts.")
    parser.add_argument(
        "--acts",
        type=str,
        default="",
        help="Comma-separated act keys (e.g. act0,act1 or act2,act3). Defaults to all existing acts.",
    )
    parser.add_argument(
        "--combined-out",
        type=pathlib.Path,
        default=None,
        help="Optional path for combined Markdown preview of selected acts.",
    )
    parser.add_argument(
        "--combined-title",
        type=str,
        default="《晨风镇物语：断风之盟》台词试读本",
        help="Heading for combined Markdown preview.",
    )
    args = parser.parse_args()

    selected_keys = {k.strip() for k in args.acts.split(",") if k.strip()} if args.acts else None

    pairs = []
    for act_key, json_path, md_path in ALL_ACT_PAIRS:
        if selected_keys is not None:
            if act_key in selected_keys:
                pairs.append((act_key, json_path, md_path))
        elif json_path.exists():
            pairs.append((act_key, json_path, md_path))

    if not pairs:
        raise RuntimeError("No matching dialogue JSON files found to export.")

    combined_parts: list[str] = [
        f"# {args.combined_title}",
        "",
        "> 说明：本文件由 `tools/dialogue/export_dialogue_md.py` 自动从游戏 JSON 对话树导出，全量通过 `lint_dialogue.py` 字数、术语、口头禅频次与道具伏笔时序校验。",
        "",
    ]

    for _, json_path, md_path in pairs:
        if not json_path.exists():
            raise FileNotFoundError(f"Missing dialogue JSON: {json_path}")
        data = json.loads(json_path.read_text(encoding="utf-8"))
        md_text = render_act_markdown(data)
        md_path.parent.mkdir(parents=True, exist_ok=True)
        md_path.write_text(md_text, encoding="utf-8")
        print(f"Exported {md_path} ({len(md_text.encode('utf-8'))} bytes)")
        combined_parts.append(md_text)

    if args.combined_out is not None:
        args.combined_out.parent.mkdir(parents=True, exist_ok=True)
        combined_text = "\n".join(combined_parts).rstrip() + "\n"
        args.combined_out.write_text(combined_text, encoding="utf-8")
        print(f"Exported combined preview {args.combined_out} ({len(combined_text.encode('utf-8'))} bytes)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
