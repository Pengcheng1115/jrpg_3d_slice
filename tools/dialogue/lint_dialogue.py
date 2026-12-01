#!/usr/bin/env python3
"""Automated quality linter for dialogue JSON trees and supporting Markdown specs."""

from __future__ import annotations

import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data" / "dialogue"
DOCS_DIR = ROOT / "docs"
PLAZA_GD = ROOT / "godot_project" / "scripts" / "town" / "ff9_plaza_controller.gd"

REQUIRED_ACTS = [
    DATA_DIR / "act0_prologue.json",
    DATA_DIR / "act1_chapter1.json",
]

FORBIDDEN_TERMS = [
    "灰肺",
    "灰肺病",
    "风压公社",
    "清算公社",
    "6 个迷宫",
    "6 座迷宫",
    "6 迷宫",
    "俄耳甫斯",
    "老托马",
    "哦，我的天",
    "哦天呐",
    "我的老天爷",
    "该死的混蛋",
    "可恶的家伙",
    "我向你保证",
    "以女神之名发誓",
    "看在老天的份上",
    "你这个蠢驴",
    "宏观供需",
    "垄断杠杆",
    "能源资本",
    "边际成本",
    "流动性危机",
    "系统性风险",
    "魔石",
    "风晶石",
    "元素脉",
    "魔素",
    "天空风琴",
    "风之圣琴",
    "莫里斯先生",
    "赛勒斯主教",
]

FORBIDDEN_REGEX = [
    (r"\bD6\b", "forbidden_D6"),
    (r"\$", "dollar_sign"),
    (r"\\frac|\\sqrt|\\times|\\cdot|\\left|\\right", "latex_syntax"),
]

# Skill names & UI terms forbidden outside Prologue tutorial scenes (P0_S01, P0_S03)
SKILL_NAMES = [
    "烈风斩",
    "朔风一闪",
    "天岚横扫",
    "风印共鸣",
    "疾风神乐",
    "苍穹断界斩",
    "铁卫震击",
    "熔炉嘲讽",
    "炽焰裂地",
    "堡垒阵线",
    "震爆重锤",
    "灰烬余温",
    "星辉愈疗",
    "圣光矢",
    "净风祈祷",
    "光壁庇佑",
    "圣辉裁决",
    "星穹原典",
    "穿云重弩",
    "响雷弹",
    "磁暴陷阱",
    "高压连射",
    "疾雷引",
    "苍狼断雷",
    "寒霜刺剑",
    "律法封锁",
    "冰环领域",
    "碎冰穿刺",
    "极寒审判",
    "霜裁折徽",
    "晨风合击",
    "熔铁破城槌",
    "凛冬星护阵",
    "终式·万籁晨风",
]

UI_JARGON_TERMS = [
    "【极限槽】",
    "极限槽",
    "【道具】",
    "嘲讽",
    "破防",
    "血线",
    "血条",
    "蓝条",
    "回血",
    "攒条",
    "读条",
    "加防",
    "减防",
    "输出",
    "伤害倍率",
    "行动条",
    "弱点条",
    "清场技",
    "极限技",
    "必杀技",
    "合击技",
    "HP",
    "MP",
    "ATK",
    "DEF",
    "SPD",
    "BOSS",
    "Boss",
    "大招",
    "普攻",
    "暴击",
]

TUTORIAL_SCENES = {"P0_S01", "P0_S03"}

# Per-scene catchphrase / address caps: (mode, term, max_allowed_per_scene)
KAI_QIE_RE = re.compile(r"(?:^|[^a-zA-Z0-9\u4e00-\u9fff])切(?![a-zA-Z0-9\u4e00-\u9fff])")
CATCHPHRASE_CAPS: dict[str, list[tuple[str, str, int]]] = {
    "kai": [("qie", "切", 2), ("substr", "小剑士", 2), ("substr", "大块头", 2)],
    "aren": [("substr", "巴隆大叔", 2), ("substr", "少废话", 1)],
    "baron": [("substr", "死不了", 1)],
    "lina": [("substr", "这位先生", 2), ("substr", "巴隆先生", 2)],
}

# Legacy 8 lines locked verbatim in godot_project/scripts/town/ff9_plaza_controller.gd
EXPECTED_LEGACY_MORRIS = [
    ("欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。", 1),
    ("你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。", 0),
    ("你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。", 2),
    ("沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！", 1),
]
EXPECTED_LEGACY_MIA = [
    ("早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？", 1),
    ("我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。", 0),
    ("还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！", 2),
    ("巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！", 3),
]

VALID_EXPR_FALLBACK = {
    0: {0},
    1: {1},
    2: {2},
    3: {3},
    4: {0},
    5: {0},
    6: {0},
    7: {2},
}


def check_address_consistency(
    speaker_id: str,
    text: str,
    nid: str,
    act_id: str,
    scene_id: str,
) -> list[dict[str, str]]:
    """Enforce character-specific forms of address from docs/voice_bible.md."""
    errors: list[dict[str, str]] = []

    def require_suffix(name: str, required: str) -> None:
        idx = 0
        while True:
            pos = text.find(name, idx)
            if pos == -1:
                break
            if not text.startswith(required, pos):
                errors.append(
                    {
                        "node_id": nid,
                        "rule": "address_consistency",
                        "detail": f"{speaker_id} 提到「{name}」时未使用标准称呼「{required}」: {text}",
                    }
                )
                break
            idx = pos + len(name)

    def forbid_substr(bad: str) -> None:
        if bad in text:
            errors.append(
                {
                    "node_id": nid,
                    "rule": "address_consistency",
                    "detail": f"{speaker_id} 出现了违背语气卡的称呼「{bad}」: {text}",
                }
            )

    pre_vera_defect = (
        act_id in {"act0_prologue", "act1_chapter1", "act2_chapter2", "act3_chapter3"}
        or scene_id in {"C4_S01", "C4_S02", "C4_S03", "C4_S04"}
    )
    vera_plain_phase = (
        scene_id in {"C4_S05", "C4_S06", "C4_S07", "C5_S01", "C5_S02"}
        or (scene_id == "C5_S03" and nid < "C5_S03_023")
    )
    post_cliff_rescue = (
        (scene_id == "C5_S03" and nid >= "C5_S03_023")
        or scene_id in {"C5_S04", "C5_S05", "C5_S06", "C5_S07"}
        or act_id in {"act6_chapter6", "act7_ending"}
    )
    pre_kai_intro = scene_id in {"P0_S06", "C1_S01", "C1_S02"}

    if pre_kai_intro and speaker_id in {"aren", "baron", "lina"} and "凯伊" in text:
        errors.append(
            {
                "node_id": nid,
                "rule": "ledger_chronology_address",
                "detail": f"{scene_id} 在 C1_S03 互报姓名之前，{speaker_id} 提前喊出了「凯伊」: {text}",
            }
        )

    if speaker_id == "aren":
        require_suffix("巴隆", "巴隆大叔")
        require_suffix("莫里斯", "莫里斯爷爷")
        forbid_substr("巴隆先生")
        forbid_substr("莫里斯镇长")
        if pre_vera_defect or vera_plain_phase:
            forbid_substr("维拉姐")
        if scene_id in {"C4_S06", "C4_S07", "C5_S01", "C5_S02"} or (scene_id == "C5_S03" and nid < "C5_S03_023"):
            forbid_substr("维拉监察官")
        if post_cliff_rescue:
            require_suffix("维拉", "维拉姐")
            forbid_substr("维拉监察官")
        forbid_substr("维拉大人")
    elif speaker_id == "baron":
        forbid_substr("巴隆大叔")
        forbid_substr("巴隆先生")
        forbid_substr("凯伊小哥")
        forbid_substr("莫里斯爷爷")
        if pre_vera_defect or vera_plain_phase or post_cliff_rescue:
            forbid_substr("维拉姐")
    elif speaker_id == "lina":
        require_suffix("巴隆", "巴隆先生")
        require_suffix("莫里斯", "莫里斯镇长")
        forbid_substr("巴隆大叔")
        forbid_substr("莫里斯爷爷")
        if pre_vera_defect or vera_plain_phase:
            forbid_substr("维拉姐")
        if scene_id in {"C4_S06", "C4_S07", "C5_S01", "C5_S02"} or (scene_id == "C5_S03" and nid < "C5_S03_023"):
            forbid_substr("维拉大人")
            forbid_substr("维拉监察官")
        if post_cliff_rescue:
            require_suffix("维拉", "维拉姐")
            forbid_substr("维拉大人")
            forbid_substr("维拉监察官")
    elif speaker_id == "kai":
        forbid_substr("巴隆大叔")
        forbid_substr("巴隆先生")
        forbid_substr("巴隆")
        forbid_substr("莫里斯爷爷")
        forbid_substr("莫里斯镇长")
    elif speaker_id == "vera":
        forbid_substr("巴隆大叔")
        forbid_substr("巴隆先生")
        forbid_substr("维拉姐")
        if pre_vera_defect or scene_id == "C4_S05":
            forbid_substr("巴隆")
        forbid_substr("莫里斯爷爷")
        forbid_substr("凯伊小哥")
    elif speaker_id in {"hector", "hawk", "cyrus"}:
        forbid_substr("巴隆大叔")
        forbid_substr("巴隆先生")
        forbid_substr("莫里斯爷爷")
        forbid_substr("维拉姐")
        if speaker_id in {"cyrus", "hawk"}:
            forbid_substr("莉娜姐")
    elif speaker_id == "mia":
        require_suffix("巴隆", "巴隆大叔")
        require_suffix("莉娜", "莉娜姐")
        forbid_substr("莫里斯先生")
        forbid_substr("巴隆先生")
    elif speaker_id == "lorne":
        forbid_substr("巴隆大叔")
        forbid_substr("巴隆先生")
        forbid_substr("莫里斯爷爷")
        forbid_substr("莉娜姐")

    return errors


def check_chronology(
    act_id: str,
    scene_id: str,
    nid: str,
    ntype: str,
    text: str,
) -> list[dict[str, str]]:
    """Enforce introduce-before-use chronology from docs/props_and_foreshadowing_ledger.md."""
    errors: list[dict[str, str]] = []
    banned_here: list[str] = []

    if act_id in {"act0_prologue", "act1_chapter1"}:
        banned_here.extend(
            [
                "铁卫逃兵",
                "叛逃修女",
                "叛逃圣女",
                "维恩家",
                "亚瑟",
                "伊蕾娜",
                "奥菲斯",
                "记忆音晶",
                "第零号记忆音晶",
                "半截断剑",
                "冰苔净风汤",
                "平价麦种船契",
                "分散分流阀蓝图",
                "常风",
                "赛勒斯",
                "雷恩哈特",
                "赫克托",
            ]
        )
        if act_id == "act0_prologue" or scene_id in {"C1_S01", "C1_S02", "C1_S03", "C1_S04", "C1_S05"}:
            banned_here.append("霍克")
    elif act_id == "act2_chapter2":
        banned_here.extend(
            [
                "奥菲斯",
                "亚瑟",
                "伊蕾娜",
                "记忆音晶",
                "第零号记忆音晶",
                "半截断剑",
                "平价麦种船契",
                "冰苔净风汤",
                "常风",
                "赛勒斯",
                "赫克托",
                "铁卫逃兵",
                "叛逃修女",
                "叛逃圣女",
                "维恩家",
            ]
        )
        if scene_id in {"C2_S01", "C2_S02", "C2_S03", "C2_S04", "C2_S05"}:
            banned_here.append("分散分流阀蓝图")
        if scene_id in {"C2_S01", "C2_S02", "C2_S03", "C2_S04", "C2_S05", "C2_S06"}:
            banned_here.append("雷恩哈特")
    elif act_id == "act3_chapter3":
        banned_here.extend(
            [
                "半截断剑",
                "冰苔净风汤",
                "常风",
                "赫克托",
                "铁卫逃兵",
            ]
        )
        if scene_id in {"C3_S01", "C3_S02", "C3_S03", "C3_S04"}:
            banned_here.extend(["奥菲斯", "亚瑟", "伊蕾娜", "记忆音晶", "第零号记忆音晶"])
        if scene_id in {"C3_S01", "C3_S02", "C3_S03", "C3_S04", "C3_S05", "C3_S06"}:
            banned_here.append("平价麦种船契")
    elif act_id == "act4_chapter4":
        banned_here.extend(
            [
                "半截断剑",
                "维恩家半截断剑",
                "冰苔净风汤",
                "常风",
                "赫克托",
                "铁卫逃兵",
                "书记官手记",
            ]
        )
    elif act_id == "act5_chapter5":
        banned_here.append("常风")
        if scene_id == "C5_S01":
            banned_here.append("铁卫逃兵")
        if scene_id in {"C5_S01", "C5_S02", "C5_S03"}:
            banned_here.append("赫克托")
        if scene_id in {"C5_S01", "C5_S02", "C5_S03", "C5_S04"}:
            banned_here.extend(["半截断剑", "维恩家半截断剑", "书记官手记"])
        if scene_id in {"C5_S01", "C5_S02", "C5_S03", "C5_S04", "C5_S05"}:
            banned_here.append("冰苔净风汤")

    # Sidequest-only endgame weapons must never leak into main-story dialogue;
    #《新晨风盟约》only appears in C7_S07 true-ending epilogue.
    banned_here.extend(["灰砧", "澄钟", "断雷", "霜裁"])
    if scene_id != "C7_S07":
        banned_here.append("新晨风盟约")

    if ntype in {"line", "choice", "stage", "awaken_trigger"}:
        for term in banned_here:
            if term in text:
                errors.append(
                    {
                        "node_id": nid,
                        "rule": "ledger_chronology",
                        "detail": f"在「{scene_id}」提前出现尚未出场/解禁的道具或称谓「{term}」: {text}",
                    }
                )
    return errors


def check_non_tutorial_ui_and_skills(
    scene_id: str,
    nid: str,
    ntype: str,
    text: str,
) -> list[dict[str, str]]:
    """Ban combat skill names & UI jargon outside Prologue tutorial scenes (P0_S01, P0_S03)."""
    if scene_id in TUTORIAL_SCENES:
        return []
    errors: list[dict[str, str]] = []
    if ntype in {"line", "choice", "stage", "battle_trigger", "awaken_trigger"}:
        for term in SKILL_NAMES + UI_JARGON_TERMS:
            if term in text:
                errors.append(
                    {
                        "node_id": nid,
                        "rule": "non_tutorial_ui_or_skill",
                        "detail": f"序章教学外节点「{ntype}」禁止出现技能名或 UI 术语「{term}」: {text}",
                    }
                )
    return errors


def check_forbidden(text: str, location_label: str) -> list[dict[str, str]]:
    hits: list[dict[str, str]] = []
    for term in FORBIDDEN_TERMS:
        if term in text:
            hits.append(
                {
                    "location": location_label,
                    "rule": "forbidden_term",
                    "detail": f"命中禁用词「{term}」",
                }
            )
    for pat, rule_name in FORBIDDEN_REGEX:
        if re.search(pat, text):
            hits.append(
                {
                    "location": location_label,
                    "rule": rule_name,
                    "detail": f"命中禁用格式正则 `{pat}`",
                }
            )
    return hits


def main() -> int:
    blocking_errors: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    dialogue_files = sorted(DATA_DIR.glob("act*.json"))
    for req in REQUIRED_ACTS:
        if req not in dialogue_files:
            blocking_errors.append({"file": str(req), "rule": "missing_file", "detail": "必需剧本文件不存在"})

    seen_ids: set[str] = set()
    legacy_morris_found: list[tuple[str, int]] = []
    legacy_mia_found: list[tuple[str, int]] = []

    stats: dict[str, Any] = {
        "files_checked": [],
        "total_scenes": 0,
        "total_nodes": 0,
        "total_lines": 0,
        "new_lines_count": 0,
        "new_lines_max_len": 0,
        "new_lines_over_45": 0,
        "legacy_lines_count": 0,
        "max_consecutive_same_speaker": 0,
        "term_violations": 0,
        "address_violations": 0,
        "catchphrase_violations": 0,
        "ui_skill_violations": 0,
        "chronology_violations": 0,
        "graph_violations": 0,
        "expr_violations": 0,
    }

    for fpath in dialogue_files:
        data = json.loads(fpath.read_text(encoding="utf-8"))
        act_id = data.get("act_id", fpath.stem)
        stats["files_checked"].append(str(fpath.relative_to(ROOT)))

        for sc in data.get("scenes", []):
            stats["total_scenes"] += 1
            sid = sc.get("scene_id", "")
            nodes = sc.get("nodes", [])
            if not nodes:
                blocking_errors.append({"scene_id": sid, "rule": "empty_scene", "detail": "场景无节点"})
                continue

            for field_name in ("scene_title", "location", "trigger"):
                for hit in check_forbidden(str(sc.get(field_name, "")), f"{sid}.{field_name}"):
                    blocking_errors.append(hit)
                    stats["term_violations"] += 1

            scene_node_ids: set[str] = set()
            for n in nodes:
                nid = n.get("id", "")
                if not nid:
                    blocking_errors.append({"scene_id": sid, "rule": "missing_id", "detail": "节点缺少 id"})
                    continue
                if nid in seen_ids:
                    blocking_errors.append({"node_id": nid, "rule": "duplicate_id", "detail": "节点 id 重复"})
                seen_ids.add(nid)
                scene_node_ids.add(nid)

            adjacency: dict[str, list[str]] = {}
            for n in nodes:
                nid = n.get("id", "")
                ntype = n.get("type", "")
                targets: list[str] = []
                if ntype == "choice":
                    choices = n.get("choices", [])
                    if not choices:
                        blocking_errors.append({"node_id": nid, "rule": "empty_choices", "detail": "choice 节点缺少 choices"})
                        stats["graph_violations"] += 1
                    for ch in choices:
                        t = ch.get("next_id", "")
                        if t != "END_SCENE" and t not in scene_node_ids:
                            blocking_errors.append({"node_id": nid, "rule": "dangling_next_id", "detail": f"选项跳转不存在节点 {t}"})
                            stats["graph_violations"] += 1
                        elif t != "END_SCENE":
                            targets.append(t)
                        lbl = ch.get("label", "")
                        for hit in check_forbidden(lbl, f"{nid}.choice"):
                            blocking_errors.append(hit)
                            stats["term_violations"] += 1
                        for hit in check_non_tutorial_ui_and_skills(sid, nid, "choice", lbl):
                            blocking_errors.append(hit)
                            stats["ui_skill_violations"] += 1
                        for hit in check_chronology(act_id, sid, nid, "choice", lbl):
                            blocking_errors.append(hit)
                            stats["chronology_violations"] += 1
                else:
                    t = n.get("next_id", "")
                    if t != "END_SCENE" and t not in scene_node_ids:
                        blocking_errors.append({"node_id": nid, "rule": "dangling_next_id", "detail": f"next_id 指向不存在节点 {t}"})
                        stats["graph_violations"] += 1
                    elif t != "END_SCENE":
                        targets.append(t)
                adjacency[nid] = targets

            visited: set[str] = set()
            stack = [nodes[0]["id"]]
            while stack:
                cur = stack.pop()
                if cur in visited:
                    continue
                visited.add(cur)
                stack.extend(adjacency.get(cur, []))
            unreachable = scene_node_ids - visited
            if unreachable:
                blocking_errors.append(
                    {
                        "scene_id": sid,
                        "rule": "unreachable_nodes",
                        "detail": f"存在不可达死节点: {sorted(unreachable)}",
                    }
                )
                stats["graph_violations"] += len(unreachable)

            consec_speaker = None
            consec_count = 0
            prev_next_id = None
            scene_phrase_counts: dict[tuple[str, str], int] = {}

            for n in nodes:
                stats["total_nodes"] += 1
                nid = n.get("id", "")
                ntype = n.get("type", "")
                sp_id = n.get("speaker_id", "")
                text = n.get("text", "")
                expr_idx = n.get("expr_idx", -1)
                fb_idx = n.get("fallback_expr_idx", -1)
                is_legacy = bool(n.get("legacy_verbatim", False))

                if prev_next_id is not None and prev_next_id != nid:
                    consec_speaker = None
                    consec_count = 0

                if not isinstance(expr_idx, int) or not (0 <= expr_idx <= 7):
                    blocking_errors.append({"node_id": nid, "rule": "invalid_expr", "detail": f"非法 expr_idx: {expr_idx}"})
                    stats["expr_violations"] += 1
                elif not isinstance(fb_idx, int) or fb_idx not in VALID_EXPR_FALLBACK.get(expr_idx, set()):
                    blocking_errors.append({"node_id": nid, "rule": "invalid_fallback_expr", "detail": f"expr_idx={expr_idx} 的回退槽 {fb_idx} 不符合规范"})
                    stats["expr_violations"] += 1

                for hit in check_forbidden(text, nid):
                    blocking_errors.append(hit)
                    stats["term_violations"] += 1

                for hit in check_non_tutorial_ui_and_skills(sid, nid, ntype, text):
                    blocking_errors.append(hit)
                    stats["ui_skill_violations"] += 1

                for hit in check_chronology(act_id, sid, nid, ntype, text):
                    blocking_errors.append(hit)
                    stats["chronology_violations"] += 1

                if ntype == "line":
                    stats["total_lines"] += 1
                    if sp_id == consec_speaker:
                        consec_count += 1
                    else:
                        consec_speaker = sp_id
                        consec_count = 1
                    stats["max_consecutive_same_speaker"] = max(stats["max_consecutive_same_speaker"], consec_count)
                    if consec_count > 3 and not is_legacy:
                        blocking_errors.append(
                            {
                                "node_id": nid,
                                "rule": "consecutive_monologue",
                                "detail": f"{sp_id} 连续气泡达到 {consec_count} 句（上限 3 句）",
                            }
                        )

                    if sp_id in CATCHPHRASE_CAPS:
                        for mode, term, max_allowed in CATCHPHRASE_CAPS[sp_id]:
                            cnt = len(KAI_QIE_RE.findall(text)) if mode == "qie" else text.count(term)
                            if cnt:
                                key = (sp_id, term, max_allowed)
                                scene_phrase_counts[key] = scene_phrase_counts.get(key, 0) + cnt

                    if is_legacy:
                        stats["legacy_lines_count"] += 1
                        if sp_id == "morris":
                            legacy_morris_found.append((text, expr_idx))
                        elif sp_id == "mia":
                            legacy_mia_found.append((text, expr_idx))
                    else:
                        stats["new_lines_count"] += 1
                        tlen = len(text)
                        stats["new_lines_max_len"] = max(stats["new_lines_max_len"], tlen)
                        if tlen > 45:
                            stats["new_lines_over_45"] += 1
                            blocking_errors.append(
                                {
                                    "node_id": nid,
                                    "rule": "line_too_long",
                                    "detail": f"新台词长度 {tlen} > 45 字: {text}",
                                }
                            )
                        addr_errs = check_address_consistency(sp_id, text, nid, act_id, sid)
                        if addr_errs:
                            blocking_errors.extend(addr_errs)
                            stats["address_violations"] += len(addr_errs)

                    prev_next_id = n.get("next_id", "")
                else:
                    consec_speaker = None
                    consec_count = 0
                    prev_next_id = None

            for (sp_id, term, max_allowed), total_cnt in scene_phrase_counts.items():
                if total_cnt > max_allowed:
                    stats["catchphrase_violations"] += 1
                    blocking_errors.append(
                        {
                            "scene_id": sid,
                            "rule": "catchphrase_over_limit",
                            "detail": f"{sp_id} 的口头禅/称谓「{term}」在单场出现 {total_cnt} 次（上限 {max_allowed} 次）",
                        }
                    )

    if legacy_morris_found != EXPECTED_LEGACY_MORRIS:
        blocking_errors.append(
            {
                "rule": "legacy_verbatim_morris",
                "detail": f"莫里斯 4 句原台词未严格保留: got={legacy_morris_found}",
            }
        )
    if legacy_mia_found != EXPECTED_LEGACY_MIA:
        blocking_errors.append(
            {
                "rule": "legacy_verbatim_mia",
                "detail": f"米娅 4 句原台词未严格保留: got={legacy_mia_found}",
            }
        )
    if PLAZA_GD.exists():
        gd_text = PLAZA_GD.read_text(encoding="utf-8")
        for line_txt, _ in EXPECTED_LEGACY_MORRIS + EXPECTED_LEGACY_MIA:
            if line_txt not in gd_text:
                blocking_errors.append(
                    {
                        "rule": "plaza_gd_mismatch",
                        "detail": f"ff9_plaza_controller.gd 未找到原台词: {line_txt}",
                    }
                )

    md_scan_list = [
        "voice_bible.md",
        "portrait_expression_manifest.md",
        "scene_outline_all_acts.md",
        "props_and_foreshadowing_ledger.md",
    ] + [p.name for p in sorted(DOCS_DIR.glob("script_act*.md"))]

    for md_name in md_scan_list:
        p = DOCS_DIR / md_name
        if not p.exists():
            continue
        txt = p.read_text(encoding="utf-8")
        # For props_and_foreshadowing_ledger.md, skip the explicit "old deleted NPC" note when checking FORBIDDEN_TERMS?
        # Wait: props_and_foreshadowing_ledger.md mentions `老托马` and `灰肺` only as deleted references if listed;
        # check strictly for $ / LaTeX on ledger, and FORBIDDEN_TERMS on voice/portrait/outline/scripts.
        if md_name == "props_and_foreshadowing_ledger.md":
            for pat, rule_name in [(r"\$", "dollar_sign"), (r"\\frac|\\sqrt|\\times|\\cdot|\\left|\\right", "latex_syntax")]:
                if re.search(pat, txt):
                    blocking_errors.append({"location": md_name, "rule": rule_name, "detail": f"命中禁用格式正则 `{pat}`"})
                    stats["term_violations"] += 1
        else:
            for hit in check_forbidden(txt, md_name):
                blocking_errors.append(hit)
                stats["term_violations"] += 1

    for md_name in ["story_bible_v1.1.md", "glossary.md"]:
        p = DOCS_DIR / md_name
        if not p.exists():
            continue
        txt = p.read_text(encoding="utf-8")
        for pat, rule_name in [(r"\$", "dollar_sign"), (r"\\frac|\\sqrt|\\times|\\cdot|\\left|\\right", "latex_syntax")]:
            if re.search(pat, txt):
                blocking_errors.append({"location": md_name, "rule": rule_name, "detail": f"命中禁用格式正则 `{pat}`"})
                stats["term_violations"] += 1

    report = {
        "overall_status": "PASS" if not blocking_errors else "FAIL",
        "blocking_errors_count": len(blocking_errors),
        "warnings_count": len(warnings),
        "stats": stats,
        "blocking_errors": blocking_errors,
        "warnings": warnings,
    }

    report_path = DOCS_DIR / "dialogue_lint_report.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"overall_status": report["overall_status"], "blocking_errors": len(blocking_errors), "stats": stats}, ensure_ascii=False, indent=2))
    return 0 if not blocking_errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
