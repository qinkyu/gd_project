"""레일·컷신 (G4a) — D11 구조·참조 검사 · D12 컷신 검사 · 효과 칸 구조화 (system 6.6 · 6.3 CS · 부록 D11·D12).

- D11은 데이터만 보고 알 수 있는 것만 맡음. 루틴 시각과 맞춰 보는 것(RL11 · gate 노드 시각 · NPC 위치 ·
  자동 도착 예정)은 Godot 봇 시험 test_rail이 실제 규칙으로 돌려 확인 (G4 결정 3·4)
- 효과: rail.effect · player_action.effect → effect_x [{k, who, to, name, op, x}] (대사 effect_x와 같은 모양)
- 컷신: 대사와 같은 ctl 흐름(go · cases · skip)을 풀어 둠 → Godot DialogueRunner가 그대로 재생 (CS4)
"""
import re
from typing import Dict, List, Set, Tuple

from common import Issues, Row, Sheet
from dialogues import EFFECT_RE, _effect, resolve_dialogue

ONLY_RE = re.compile(r"^(wait|sleep|sleep:\d+|bookmark_save|bookmark_load|talk:[a-z0-9_]+|strike:[a-z0-9_]+|act:[a-z0-9_]+)$")
TALKED_RE = re.compile(r"\btalked\(\s*([a-z0-9_]+)\s*\)")
STAGE_ATOM_RE = re.compile(r"mem\.rail_stage\s*(==|<=|>=|<|>|!=)\s*(\d+)")
MOVE_GOAL_RE = re.compile(r"^phil\.place\s*==\s*[a-z0-9_]+$")


def _split_rails(sheet: Sheet) -> List[Tuple[str, List[Row]]]:
    out: List[Tuple[str, List[Row]]] = []
    for r in sheet.out_rows:
        rid = str(r.get("rail", ""))
        if out and out[-1][0] == rid:
            out[-1][1].append(r)
        else:
            out.append((rid, [r]))
    return out


def _places_of(sheets: Dict[str, Sheet]) -> Set[str]:
    return {str(r["id"]) for r in sheets["place"].out_rows}


def _expand_places(spec: str, places: Set[str]) -> Set[str]:
    out: Set[str] = set()
    for part in spec.split("|"):
        part = part.strip()
        if part.endswith("*"):
            out |= {p for p in places if p.startswith(part[:-1])}
        elif part:
            out.add(part)
    return out


def _stage_ok(cond: str, stage: int) -> bool:
    """gate 노드 cond의 단계 조건(mem.rail_stage 비교)이 이 단계를 포함하는가 — 단계 조건이 없으면 통과 (RL14-1)."""
    atoms = STAGE_ATOM_RE.findall(cond)
    if not atoms:
        return True
    ops = {"==": stage.__eq__, "<=": stage.__le__, ">=": stage.__ge__, "<": stage.__lt__, ">": stage.__gt__, "!=": stage.__ne__}
    return any(ops[op](int(n)) for op, n in atoms)


def check_rails(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues, report: List[str]) -> None:
    """D11 — 데이터만 보는 검사 (봇 시험이 맡는 것은 위 설명)."""
    if "rail" not in sheets:
        return
    sheet = sheets["rail"]
    places = _places_of(sheets)
    chars = {str(r["id"]): r for r in sheets["character"].out_rows}
    acts = {str(r["id"]): r for r in sheets["player_action"].out_rows}
    dialogues = ids.get("dialogue", set())
    seat_places = {str(r["place"]) for r in sheets["spot"].out_rows if str(r.get("name", "")).startswith("seat_")}
    seen: Set[str] = set()
    missing_gate: List[str] = []
    for rid, rows in _split_rails(sheet):
        w0 = f"rail:{rows[0]['_line']}"
        if rid in seen:
            issues.error(w0, f"레일 {rid}의 행이 떨어져 있음 — 한 레일은 이어진 행 (RL1)")
        seen.add(rid)
        if not rows[0].get("start"):
            issues.error(f"{w0} start", f"레일 {rid} 첫 행에 start가 없음 (RL1)")
        stage_m = re.search(r"mem\.rail_stage\s*==\s*(\d+)", str(rows[0].get("start", "")))
        stage = int(stage_m.group(1)) if stage_m else 0
        free = "mem.free_play" in str(rows[0].get("start", ""))
        labels: Set[str] = set()
        report.append(f"## {rid}" + (f" (단계 {stage})" if stage else ""))
        report.append("")
        report.append("| step | label | from | goal | deadline | go | gate | late | only |")
        report.append("|---|---|---|---|---|---|---|---|---|")
        for i, r in enumerate(rows):
            w = f"rail:{r['_line']}"
            if i > 0:
                for k in ("start", "cancel"):
                    if r.get(k):
                        issues.error(f"{w} {k}", f"{k}는 레일 첫 행에만 (RL1)")
            if r.get("step") != i + 1:
                issues.error(f"{w} step", f"step {r.get('step')} — 1부터 이어져야 함 ({i + 1}, RL2)")
            label = str(r.get("label", ""))
            if label in labels:
                issues.error(f"{w} label", f"레일 {rid} 안 label {label} 중복 (G4 결정 11)")
            labels.add(label)
            report.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
                r.get("step"), label, _hm(r.get("from")), str(r.get("goal", "")).replace("|", "\\|"), _hm(r.get("deadline")),
                r.get("go", ""), str(r.get("gate", "")).replace("|", " · "), r.get("late", ""), str(r.get("only", "")).replace("|", " · ")))
            # 장소·인물·행동 id (RL4~RL7 · FO1 · RL5-1)
            spec = str(r.get("places", ""))
            for part in [p.strip() for p in spec.split("|") if p.strip()]:
                if part.endswith("*"):
                    if not any(p.startswith(part[:-1]) for p in places):
                        issues.error(f"{w} places", f"{part} — 그 접두어의 장소가 없음 (RL4)")
                elif part not in places:
                    issues.error(f"{w} places", f"없는 장소 {part} (RL4)")
            route = str(r.get("route_to", ""))
            if route and route not in places and route not in chars:
                issues.error(f"{w} route_to", f"없는 장소·인물 {route} (RL4)")
            for part in [p.strip() for p in str(r.get("barks", "")).split("|") if p.strip()]:
                pl, _, bark = part.partition(":")
                if pl not in places:
                    issues.error(f"{w} barks", f"없는 장소 {pl} (RL7)")
                if bark not in dialogues:
                    issues.error(f"{w} barks", f"없는 bark {bark} (RL7)")
            for k in ("strike",):
                for who in [p.strip() for p in str(r.get(k, "")).split("|") if p.strip()]:
                    if who not in chars:
                        issues.error(f"{w} {k}", f"없는 인물 {who} (RL6)")
            gate = [p.strip() for p in str(r.get("gate", "")).split("|") if p.strip()]
            for g in gate:
                who, _, lab = g.partition(":")
                if who not in chars:
                    issues.error(f"{w} gate", f"없는 인물 {who} (RL5-1)")
                    continue
                rs = "npc_%03d" % int(chars[who].get("sheet_num", 0)) if isinstance(chars[who].get("sheet_num"), int) else ""
                if rs not in sheets:
                    missing_gate.append(f"{rid} {label} — {g} (루틴 시트 없음)")
                    continue
                table = sheets[rs].extra.get("labels", {})
                assert isinstance(table, dict)
                if lab not in table:
                    issues.error(f"{w} gate", f"{who} 루틴에 label {lab}가 없음 (RL5-1 · RL14-1)")
                elif stage:
                    row = sheets[rs].out_rows[int(table[lab])]
                    # stage_force 묶음은 단계 조건이 거짓이어도 같은 대사를 interrupt로 검 (RL12-3) → 검사 밖
                    if not str(row.get("_tpl", "")).startswith("stage_force") and not _stage_ok(str(row.get("cond", "")), stage):
                        issues.error(f"{w} gate", f"{g} 노드의 단계 조건 {row.get('cond')!r}에 단계 {stage}가 빠짐 (RL12-1)")
            only = [p.strip() for p in str(r.get("only", "")).split("|") if p.strip()]
            for o in only:
                if not ONLY_RE.match(o):
                    issues.error(f"{w} only", f"only 값 {o!r}가 목록 밖 (FO1)")
                elif o.startswith(("talk:", "strike:")) and o.split(":", 1)[1] not in chars:
                    issues.error(f"{w} only", f"없는 인물 {o} (FO1)")
                elif o.startswith("act:") and o[4:] not in acts:
                    issues.error(f"{w} only", f"player_action에 없는 행동 {o} (FO1)")
            # 늦음 (RL5 · RL5-2)
            late = str(r.get("late", "none") or "none")
            late_act = str(r.get("late_act", ""))
            if late == "execute":
                if late_act not in acts:
                    issues.error(f"{w} late_act", f"없는 행동 {late_act!r} (RL5)")
                elif acts[late_act].get("kind") != "situation":
                    issues.error(f"{w} late_act", f"{late_act}가 situation 행동이 아님 (RL5)")
            elif late_act:
                issues.error(f"{w} late_act", "late가 execute가 아닌데 late_act가 참 (RL5)")
            if late == "hurry" and not route:
                issues.error(f"{w} route_to", "late = hurry인데 route_to가 빔 (RL5)")
            if gate and late not in ("none", "hurry"):
                issues.error(f"{w} late", "gate를 채운 구간의 late는 none·hurry만 (RL5-2)")
            # 자동 이동 (RL4-1)
            go = str(r.get("go", "") or "free")
            if go == "auto":
                if not route:
                    issues.error(f"{w} route_to", "go = auto인데 route_to가 빔 (RL4-1)")
                if late != "none":
                    issues.error(f"{w} late", "go = auto 구간의 late는 none (RL4-1)")
            goal = str(r.get("goal", ""))
            if stage and MOVE_GOAL_RE.match(goal) and go != "auto" and not gate and late != "execute":
                issues.warn(f"{w} go", f"레일 단계의 이동 구간인데 go = free · gate·execute 없음 (6.6 이동 자유 없음)")
            # 대화 목표 (RL5-2)
            for dlg in TALKED_RE.findall(goal):
                if dlg.startswith("mo"):
                    issues.error(f"{w} goal", f"talked({dlg}) — 필의 혼잣말은 목표로 못 씀 (띄우는 곳이 없어 막힘, RL5-2)")
                elif dlg.startswith("tk"):
                    by_auto = go == "auto" and route in chars
                    by_only = any(o.startswith("talk:") for o in only)
                    if not gate and not by_auto and not by_only:
                        issues.error(f"{w} goal", f"talked({dlg}) — gate · go = auto + route_to 인물 · only = talk: 가 모두 없음 (필이 가만히 있으면 막힘, RL5-2)")
            if not spec and not route and not only:
                issues.warn(f"{w} places", "places·route_to·only가 모두 빔 — 지금 장소에 묶임 (RL4)")
            if r.get("wait_until") is not None and not (_expand_places(spec, places) & seat_places):
                issues.error(f"{w} wait_until", "기다리기 구간의 places에 seat_ 자리가 하나도 없음 (RL6 · TS4)")
            if free and late != "none":
                issues.warn(f"{w} late", "자유 이후 레일의 late는 none (RL10)")
        if not any(r.get("effect") for r in rows):
            issues.warn(f"rail:{rows[-1]['_line']} effect", f"레일 {rid}에 effect가 하나도 없음 — 끝나도 아무것도 안 바뀜 → 다음 날 같은 레일 (RL2)")
        if free and not rows[0].get("cancel"):
            issues.warn(f"{w0} cancel", f"자유 이후 레일 {rid}에 cancel이 없음 (RL10)")
        report.append("")
    report += ["## 아직 없는 gate label (루틴 시트가 없음 · RL14-1 보고)", ""] + [f"- {m}" for m in missing_gate] + [""]


def _hm(v: object) -> str:
    return "%02d:%02d" % (int(v) // 60, int(v) % 60) if isinstance(v, int) else ""


def check_effects(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """rail.effect · player_action.effect 한 항목 = 대상 (= | + | -) 값."""
    for name in ("rail", "player_action"):
        if name not in sheets:
            continue
        for r in sheets[name].out_rows:
            eff = r.get("effect")
            if isinstance(eff, str) and eff:
                for it in eff.split(" / "):
                    if it.strip() and not EFFECT_RE.match(it.strip()):
                        issues.error(f"{name}:{r['_line']} effect", f"효과 모양이 아님 {it.strip()!r} (대상 = 값 · 대상 +값 · 대상 -값)")


def add_effect_rewrites(sheets: Dict[str, Sheet], rewrite_fn) -> int:  # type: ignore[no-untyped-def]
    """rail·player_action effect → effect_x · player_action locked → locked_x. 바꾼 칸 수."""
    count = 0
    for name in ("rail", "player_action"):
        if name not in sheets:
            continue
        for r in sheets[name].out_rows:
            eff = r.get("effect")
            if isinstance(eff, str) and eff:
                r["effect_x"] = [_effect(it.strip(), rewrite_fn) for it in eff.split(" / ") if it.strip()]
                count += 1
            lk = r.get("locked")
            if name == "player_action" and isinstance(lk, str) and lk:
                # 회색 조건 (PA · CH2와 같은 모양) → locked_x [[식, bark]] · bark가 없으면 "" (G4b 행동 버튼)
                items = []
                for it in lk.split(" / "):
                    cond, _, bark = it.partition(" ? ")
                    items.append([rewrite_fn(cond.strip()), bark.strip()])
                r["locked_x"] = items
                count += 1
    return count


def check_cutscenes(sheets: Dict[str, Sheet], issues: Issues, report: List[str]) -> None:
    """D12 — 쓰는 곳의 컷신 id · 그림 id 모양 · 첫 줄 speaker · ? 묶음 닫힘 · 선택지 없음 (CS1~CS7) + 흐름 풀기."""
    if "cutscene" not in sheets:
        return
    sheet = sheets["cutscene"]
    cuts: Dict[str, List[Row]] = {}
    order: List[str] = []
    for r in sheet.out_rows:
        cid = r.get("cut")
        if isinstance(cid, str) and cid:
            cuts[cid] = [r]
            order.append(cid)
        elif order:
            cuts[order[-1]].append(r)
        else:
            issues.error(f"cutscene:{r['_line']}", "컷신 id 없이 시작 (CS2)")
    pics: List[str] = []
    for cid in order:
        rows = cuts[cid]
        if not rows[0].get("speaker"):
            issues.error(f"cutscene:{rows[0]['_line']} speaker", f"컷신 {cid} 첫 줄 speaker 빔 — 서술은 narr (CS2 · CS7)")
            continue
        open_q = False
        for r in rows:
            ctl = str(r.get("ctl", ""))
            if ctl.startswith("*"):
                issues.error(f"cutscene:{r['_line']} ctl", "컷신에는 선택지(*)가 없음 (CS4)")
            elif ctl == "?":
                open_q = True
            elif ctl == "--":
                open_q = False
            pic = r.get("pic")
            if isinstance(pic, str) and pic:
                if not re.fullmatch(re.escape(cid) + r"_\d{2}", pic):
                    issues.error(f"cutscene:{r['_line']} pic", f"그림 id {pic}가 {cid}_nn 모양이 아님 (CS3)")
                pics.append(pic)
        if open_q:
            issues.error(f"cutscene:{rows[-1]['_line']} ctl", f"컷신 {cid}의 ? 묶음이 -- 로 닫히지 않음 (CS6)")
        resolve_dialogue("cutscene", cid, rows, "", True, issues)
    used: List[Tuple[str, str]] = [("opening", "WK0"), ("end_radio", "ED5")]
    for r in sheets["ending"].out_rows:
        if isinstance(r.get("cutscene"), str) and r["cutscene"]:
            used.append((str(r["cutscene"]), f"ending:{r['_line']}"))
    for r in sheets["place"].out_rows:
        if r.get("kind") == "vehicle":
            used += [(f"{r['id']}_leave", "VH4"), (f"{r['id']}_return", "VH4")]
    for cid, why in used:
        if cid not in cuts:
            issues.error("cutscene", f"컷신 {cid}가 없음 ({why} · CS1)")
    report += ["## 컷신 (D12 보고)", ""] + [f"- {c} — {len(cuts[c])}줄" for c in order] + ["", "## 그림 목록", ""] + [f"- {p}" for p in pics] + [""]


WAKE_RE = re.compile(r"^(?:(.+?)\s+\?\s+)?([+\-~])(\d+)$")


def add_wake_rewrites(sheets: Dict[str, Sheet], rewrite_fn, issues: Issues) -> int:  # type: ignore[no-untyped-def]
    """stat.phil_wake → phil_wake_x [{op: reset | + | - | ~, n, cond_x}] (4.17 필이 깨어날 때 · 루프 끝 LE6)."""
    count = 0
    for r in sheets["stat"].out_rows:
        raw = r.get("phil_wake")
        if not isinstance(raw, str) or not raw:
            continue
        items: List[Dict[str, object]] = []
        for it in [x.strip() for x in raw.split(" / ") if x.strip()]:
            if it == "reset":
                items.append({"op": "reset", "n": 0, "cond_x": ""})
                continue
            m = WAKE_RE.match(it)
            if not m:
                issues.error(f"stat:{r['_line']} phil_wake", f"조정 항목 모양이 아님 {it!r} (reset · +N · -N · ~N · 조건 ? +N)")
                continue
            items.append({"op": m.group(2), "n": int(m.group(3)), "cond_x": rewrite_fn(m.group(1)) if m.group(1) else ""})
        r["phil_wake_x"] = items
        count += 1
    for r in sheets["stat"].out_rows:
        cap = r.get("phil_cap")
        if cap is None or cap == "":
            continue
        caps: List[Dict[str, object]] = []
        for it in [x.strip() for x in str(cap).split(" / ") if x.strip()]:
            m = CAP_RE.match(it)
            if not m:
                issues.error(f"stat:{r['_line']} phil_cap", f"상한 모양이 아님 {it!r} (N · 조건 ? N · GR3)")
                continue
            caps.append({"n": int(m.group(2)), "cond_x": rewrite_fn(m.group(1)) if m.group(1) else ""})
        r["phil_cap_x"] = caps  # GR3 — 참인 것 중 가장 큰 값 (G6c 성장 한도)
        count += 1
    return count


CAP_RE = re.compile(r"^(?:(.+?)\s+\?\s+)?(\d+)$")


BONUS_RE = re.compile(r"^([a-z_]+)\s*([+\-])(\d+)$")


def add_item_rewrites(sheets: Dict[str, Sheet], rewrite_fn, issues: Issues) -> int:  # type: ignore[no-untyped-def]
    """item.use_effect → use_effect_x (효과 모양) · item.bonus·stat_mod.bonus → bonus_x [[스탯, 정수]] (5.2 CB4 · G6b)."""
    count = 0
    for name in ("item", "stat_mod"):
        if name not in sheets:
            continue
        for r in sheets[name].out_rows:
            raw = r.get("bonus")
            if isinstance(raw, str) and raw:
                items: List[List[object]] = []
                for it in [x.strip() for x in raw.split(" / ") if x.strip()]:
                    m = BONUS_RE.match(it)
                    if not m:
                        issues.error(f"{name}:{r['_line']} bonus", f"보정 모양이 아님 {it!r} (스탯 +N · 스탯 -N)")
                        continue
                    items.append([m.group(1), int(m.group(3)) * (1 if m.group(2) == "+" else -1)])
                r["bonus_x"] = items
                count += 1
            eff = r.get("use_effect")
            if name == "item" and isinstance(eff, str) and eff:
                parts = [it.strip() for it in eff.split(" / ") if it.strip()]
                bad = [it for it in parts if not EFFECT_RE.match(it)]
                for it in bad:
                    issues.error(f"item:{r['_line']} use_effect", f"효과 모양이 아님 {it!r} (대상 = 값 · 대상 +값 · 대상 -값)")
                if not bad:
                    r["use_effect_x"] = [_effect(it, rewrite_fn) for it in parts]
                    count += 1
    for r in sheets["shop"].out_rows if "shop" in sheets else []:
        raw = r.get("price_pct")
        if raw is None or raw == "":
            continue
        m = PCT_RE.match(str(raw).strip())
        if not m:
            issues.error(f"shop:{r['_line']} price_pct", f"배율 모양이 아님 {raw!r} (N · 조건 ? N : N · SH13)")
            continue
        if m.group(1):
            r["price_pct_x"] = {"cond_x": rewrite_fn(m.group(1)), "a": int(m.group(2)), "b": int(m.group(3))}
        else:
            r["price_pct_x"] = {"cond_x": "", "a": int(m.group(4)), "b": int(m.group(4))}
        count += 1
    return count


PCT_RE = re.compile(r"^(?:(.+?)\s+\?\s+(\d+)\s*:\s*(\d+)|(\d+))$")
