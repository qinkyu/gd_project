"""대사 시트 (G3a) — ctl 흐름 풀기 · D10 검사 · effect·locked 구조화 (system 7.7 · 7.8 · 부록 D10).

흐름 풀기: 대화마다 행 번호는 대화 첫 줄 = 0인 상대 번호 (Data.dialogue(id)가 돌려주는 배열 번호)
  go    이 줄을 마친 뒤 갈 줄 (-1 = 대화 끝) — 묶음 범위 규칙(다음 같은 단계 · -- · 대화 끝)을 미리 풀어 둠
  menu  선택지 메뉴의 첫 줄에: 선택지 줄 번호들 (* · **)
  cases ? 묶음의 첫 줄에: 갈래 줄 번호들
  skip  menu·cases에서 고를 것이 없을 때 갈 줄 (CH4 · DC9)
  jump  ->이름 도착 줄 (-1 = ->end · ->back) · fail = ->fail:코드
  line  재생하는 줄인가 (대사 · 침묵 대사 · 선택지) — DT1 줄 수 세기
  who   말하는 사람 (DE1 위와 같음 · DE3 시트 주인 · 선택지 = phil)
  pick  선택지 이름 (chose())
"""
import re
from typing import Dict, List, Optional, Set, Tuple

from common import Issues, Row, Sheet

CTL_RE = re.compile(r"^(?:(\*\*?)([a-z0-9_]*)|(\?)|(--)|=([a-z0-9_]+)|->(end|back|fail:[a-z0-9_]+|[a-z0-9_]+))$")
DLG_ID_RE = re.compile(r"^(tk|ov|mo|bk)(e?)(\d{3})_[a-z0-9_]+$")
SHEET_RE = re.compile(r"^dlg_(e?)(\d{3})")
CHOSE_RE = re.compile(r"\b(?:ever_)?chose\(\s*([a-z0-9_]+)\s*,\s*([a-z0-9_]+)\s*\)")
EFFECT_RE = re.compile(r"^(rel\([^)]*\)|[A-Za-z_][A-Za-z0-9_.]*)\s*(=|\+|-)\s*(.+)$")


class Group:
    """열린 묶음 하나 (* · ** · ?)."""

    def __init__(self, kind: str, below: List[Tuple["Group", int]]) -> None:
        self.kind = kind
        self.opts: List[int] = []
        self.close = -1  # 닫힌 줄 (명시 -- · 바깥 선택지 · 대화 끝 = n)
        self.explicit = False
        self.below = below  # 이 묶음을 품은 (묶음, 선택지 번호) — 안쪽부터

    def body_end(self, k: int) -> int:
        return self.opts[k + 1] if k + 1 < len(self.opts) else self.close

    def after(self) -> int:
        return self.close + 1 if self.explicit else self.close


def _resolve(p: int, chain: List[Tuple[Group, int]], n: int) -> int:
    """위치 p에 왔을 때 묶음 범위가 끝났으면 바깥으로 (7.7 범위 규칙)."""
    for g, k in chain:
        if p == g.body_end(k):
            p = g.after()
        else:
            break
    return -1 if p >= n else p


def _owner_of(sheets: Dict[str, Sheet]) -> Dict[str, Tuple[str, str]]:
    """대사 시트 번호 키('015'·'e001') → (주인 id, 종류 npc|event)."""
    out: Dict[str, Tuple[str, str]] = {}
    for r in sheets["character"].out_rows:
        if isinstance(r.get("sheet_num"), int):
            out["%03d" % int(r["sheet_num"])] = (str(r["id"]), "npc")
    for r in sheets["event"].out_rows:
        if isinstance(r.get("sheet_num"), int):
            out["e%03d" % int(r["sheet_num"])] = (str(r["id"]), "event")
    return out


def _split(sheet: Sheet, issues: Issues) -> List[Tuple[str, List[Row]]]:
    """시트의 행을 대화별로 (build_output 찾아보기표와 같은 묶음)."""
    out: List[Tuple[str, List[Row]]] = []
    for r in sheet.out_rows:
        val = r.get("dlg")
        if isinstance(val, str) and val != "":
            out.append((val, [r]))
        elif out:
            out[-1][1].append(r)
        else:
            issues.error(f"{sheet.name}:{r['_line']}", "대화 id 없이 시작 — 대화는 시트 하나 안에만 (DS1)")
    return out


def _is_line(r: Row, kind: str) -> bool:
    if kind in ("--",):
        return False
    return any(r.get(k) for k in ("text", "anim", "speaker"))


def resolve_dialogue(sheet: str, dlg: str, rows: List[Row], owner: str, is_event: bool,
                     issues: Issues) -> None:
    n = len(rows)
    stack: List[Tuple[Group, int]] = []  # 안쪽이 끝 — (묶음, 지금 선택지 번호)
    groups: List[Group] = []
    kinds: List[str] = []
    chains: List[List[Tuple[Group, int]]] = []
    labels: Dict[str, int] = {}
    picks: Dict[str, int] = {}

    def where(i: int) -> str:
        return f"{sheet}:{rows[i]['_line']} ctl"

    def chain_now() -> List[Tuple[Group, int]]:
        return list(reversed(stack))

    def pop_to(kind: str, row: int) -> Optional[Group]:
        """kind 묶음이 열려 있으면 그 안쪽 묶음을 row에서 닫고 그 묶음을 돌려줌."""
        for depth in range(len(stack) - 1, -1, -1):
            if stack[depth][0].kind == kind:
                while len(stack) - 1 > depth:
                    g, _ = stack.pop()
                    g.close = row
                return stack[depth][0]
        return None

    for i, r in enumerate(rows):
        ctl = str(r.get("ctl", ""))
        m = CTL_RE.match(ctl) if ctl else None
        if ctl and not m:
            issues.error(where(i), f"모르는 ctl 기호 {ctl!r} (7.7 — * ** ? -- =이름 ->이름 · 3단계 이상 불가)")
            kinds.append("")
            chains.append(chain_now())
            continue
        kind = ""
        if m and m.group(1):
            kind = m.group(1)
            name = m.group(2)
            if name:
                if name in picks:
                    issues.error(where(i), f"선택지 이름 {name} 중복 (대화 안, 7.7)")
                picks[name] = i
                r["pick"] = name
            g = pop_to(kind, i)
            if kind == "**" and g is None and pop_to("*", i) is None:
                issues.error(where(i), "** 위에 열린 * 메뉴가 없음 (7.7)")
            if g is None:
                g = Group(kind, chain_now())
                groups.append(g)
                stack.append((g, -1))
                r["menu"] = []
            g.opts.append(i)
            stack[-1] = (g, len(g.opts) - 1)
        elif m and m.group(3):
            kind = "?"
            g = pop_to("?", i)
            if g is None:
                g = Group("?", chain_now())
                groups.append(g)
                stack.append((g, -1))
                r["cases"] = []
            g.opts.append(i)
            stack[-1] = (g, len(g.opts) - 1)
        elif m and m.group(4):
            kind = "--"
            if not stack:
                issues.error(where(i), "닫을 묶음이 없는 -- (7.7)")
            else:
                g, _ = stack.pop()
                g.close = i
                g.explicit = True
        elif m and m.group(5):
            kind = "="
            if m.group(5) in labels:
                issues.error(where(i), f"도착점 ={m.group(5)} 중복 (대화 안)")
            labels[m.group(5)] = i
        elif m and m.group(6):
            kind = "->"
        kinds.append(kind)
        chains.append(chain_now())
    for g, _ in stack:
        g.close = n  # 대화 끝이 닫음 (7.7 범위 규칙)

    prev_who = owner if not is_event else ""
    for i, r in enumerate(rows):
        kind = kinds[i]
        line = _is_line(r, kind)
        if line:
            r["line"] = True
        if kind in ("*", "**"):
            r["who"] = "phil"
        elif line:
            if r.get("speaker"):
                prev_who = str(r["speaker"])
            elif not prev_who:
                issues.error(f"{sheet}:{r['_line']} speaker", "이벤트 대사 첫 줄 speaker 빔 (DE3)")
            r["who"] = prev_who
        if r.get("locked") and kind not in ("*", "**"):
            issues.error(f"{sheet}:{r['_line']} locked", "locked는 선택지 줄(* · **)에만 (CH3)")
        if kind in ("*", "**", "?"):
            g, k = chains[i][0]
            r["go"] = _resolve(i + 1, chains[i], n)
            if k == 0:
                key = "menu" if kind != "?" else "cases"
                r[key] = list(g.opts)
                r["skip"] = _resolve(g.after(), g.below, n)
        elif kind == "->":
            target = str(r["ctl"])[2:]
            if target in ("end", "back"):
                r["jump"] = -1
            elif target.startswith("fail:"):
                r["jump"] = -1
                r["fail"] = target[5:]
            elif target in labels:
                r["jump"] = labels[target]
            else:
                issues.error(where(i), f"없는 도착점 ->{target} (같은 대화 안 =이름, 7.7)")
        else:
            r["go"] = _resolve(i + 1, chains[i], n)

    for g in groups:
        first = rows[g.opts[0]]
        if g.kind == "?" and all(rows[o].get("cond") for o in g.opts):
            issues.warn(f"{sheet}:{first['_line']} ctl", f"{dlg} ? 묶음에 그 외(빈 cond ?)가 없음 (DC9)")
        if g.kind != "?" and any(rows[o].get("locked") for o in g.opts) \
                and all(rows[o].get("cond") or rows[o].get("locked") for o in g.opts):
            issues.warn(f"{sheet}:{first['_line']} ctl", f"{dlg} 메뉴가 회색·숨김만 남을 수 있음 — 조건 없는 선택지(떠나기 등)를 함께 (CH4)")


def check_dialogues(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> Dict[str, Set[str]]:
    """D10 검사 + 흐름 풀기. 대화 id → 선택지 이름들을 돌려줌 (chose() 검사용)."""
    owners = _owner_of(sheets)
    picks: Dict[str, Set[str]] = {}
    voices: Dict[str, str] = {}
    for sheet in sheets.values():
        if sheet.kind != "dialogue":
            continue
        sm = SHEET_RE.match(sheet.name)
        assert sm
        key = sm.group(1) + sm.group(2)
        owner, okind = owners.get(key, ("", ""))
        if not owner:
            issues.error(sheet.name, f"시트 번호 {key}의 주인(character·event sheet_num)이 없음 (7.8)")
        for dlg, rows in _split(sheet, issues):
            m = DLG_ID_RE.match(dlg)
            if not m:
                issues.error(f"{sheet.name}:{rows[0]['_line']} dlg", f"대화 id {dlg!r}가 {{tk|ov|mo|bk}}{{e?}}{{nnn}}_이름 모양이 아님 (7.8 ID2)")
            elif m.group(2) + m.group(3) != key:
                issues.error(f"{sheet.name}:{rows[0]['_line']} dlg", f"대화 id 번호 {m.group(2)}{m.group(3)} ≠ 시트 번호 {key} (ID3)")
            resolve_dialogue(sheet.name, dlg, rows, owner, okind == "event", issues)
            picks[dlg] = {str(r["pick"]) for r in rows if r.get("pick")}
        for r in sheet.out_rows:
            v = r.get("voice")
            if isinstance(v, str) and v:
                if v in voices:
                    issues.error(f"{sheet.name}:{r['_line']} voice", f"voice id {v} 중복 (앞 {voices[v]}, 7.8)")
                voices[v] = f"{sheet.name}:{r['_line']}"
    if "cutscene" in sheets:
        for r in sheets["cutscene"].out_rows:
            v = r.get("voice")
            if isinstance(v, str) and v:
                if v in voices:
                    issues.error(f"cutscene:{r['_line']} voice", f"voice id {v} 중복 (앞 {voices[v]}, 7.8)")
                voices[v] = f"cutscene:{r['_line']}"
    # PT1 — 말을 걸 수 있는 인물(npc·animal, ID5 적용 범위)마다 거절 bark
    dialogues = ids.get("dialogue", set())
    for r in sheets["character"].out_rows:
        if r.get("kind") in ("npc", "animal") and isinstance(r.get("sheet_num"), int):
            bark = "bk%03d_busy" % int(r["sheet_num"])
            if bark not in dialogues:
                issues.error(f"character:{r['_line']}", f"{r['id']} 거절 bark {bark} 없음 (PT1 · ID5)")
    _check_chose(sheets, picks, issues)
    return picks


def _check_chose(sheets: Dict[str, Sheet], picks: Dict[str, Set[str]], issues: Issues) -> None:
    """chose(대화, 선택지) · ever_chose — 대화와 이름 붙은 선택지가 있어야 함 (7.7)."""
    for sheet in sheets.values():
        expr_keys = [k for k, t in zip(sheet.keys, sheet.types) if t == "expr"]
        for r in sheet.out_rows:
            for key in expr_keys:
                val = r.get(key)
                if not isinstance(val, str):
                    continue
                for dlg, name in CHOSE_RE.findall(val):
                    where = f"{sheet.name}:{r.get('_line', '?')} {key}"
                    if dlg not in picks:
                        if "{" not in dlg:
                            issues.error(where, f"chose({dlg}, {name}) — 없는 대화 (7.7)")
                    elif name not in picks[dlg]:
                        issues.error(where, f"chose({dlg}, {name}) — 그 대화에 *{name} 선택지가 없음 (7.7)")


def add_dialogue_rewrites(sheets: Dict[str, Sheet], rewrite_fn) -> int:  # type: ignore[no-untyped-def]
    """effect → effect_x [{k, who, name, to, op, x}] · locked → locked_x [[식, bark]] (대사 시트). 바꾼 칸 수."""
    count = 0
    for sheet in sheets.values():
        if sheet.kind != "dialogue":
            continue
        for r in sheet.out_rows:
            eff = r.get("effect")
            if isinstance(eff, str) and eff:
                r["effect_x"] = [_effect(it.strip(), rewrite_fn) for it in eff.split(" / ") if it.strip()]
                count += 1
            lk = r.get("locked")
            if isinstance(lk, str) and lk:
                items = []
                for it in lk.split(" / "):
                    cond, _, bark = it.partition(" ? ")
                    items.append([rewrite_fn(cond.strip()), bark.strip()])
                r["locked_x"] = items
                count += 1
    return count


def _effect(item: str, rewrite_fn) -> Dict[str, object]:  # type: ignore[no-untyped-def]
    m = EFFECT_RE.match(item)
    assert m, item
    lhs, op, rhs = m.group(1).replace(" ", ""), m.group(2), m.group(3).strip()
    out: Dict[str, object] = {"op": op, "x": rewrite_fn(rhs)}
    if lhs.startswith("rel("):
        a, b, kind = lhs[4:-1].split(",")
        out.update({"k": "rel", "who": a, "to": b, "name": kind})
    elif lhs.startswith("mem."):
        out.update({"k": "mem", "name": lhs[4:]})
    elif lhs.endswith(".state"):
        out.update({"k": "door", "name": lhs[:-6]})
    elif "." in lhs:
        who, stat = lhs.split(".", 1)
        out.update({"k": "stat", "who": who, "name": stat})
    else:
        out.update({"k": "var", "name": lhs})
    return out


def check_effect_shapes(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """대사 effect 한 항목 = 대상 (= | + | -) 값 (PA2 표기) · locked 한 항목 = 조건 ? bark."""
    for sheet in sheets.values():
        if sheet.kind != "dialogue":
            continue
        for r in sheet.out_rows:
            eff = r.get("effect")
            if isinstance(eff, str) and eff:
                for it in eff.split(" / "):
                    if it.strip() and not EFFECT_RE.match(it.strip()):
                        issues.error(f"{sheet.name}:{r['_line']} effect", f"효과 모양이 아님 {it.strip()!r} (대상 = 값 · 대상 +값 · 대상 -값)")
            lk = r.get("locked")
            if isinstance(lk, str) and lk:
                for it in lk.split(" / "):
                    if it.count(" ? ") > 1:
                        issues.error(f"{sheet.name}:{r['_line']} locked", f"회색 조건 한 항목에 ? 가 둘 이상 {it!r} (CH2)")
