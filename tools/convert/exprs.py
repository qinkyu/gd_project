"""식 이름 검사 — 괄호 짝 · 모르는 이름 · 없는 id (system 4.5 · 4.18 · 부록 D2 첫 줄).

문법(연산자 순서·타입)은 G2 평가기 때 검사한다. 여기서는 식 칸의 모든 모양
(조건식 · 효과 `a = b / c = d` · 보정 `attack +15` · `조건 ? 값` · `~10`)에서 이름만 본다.
"""
import re
from typing import Dict, List, Set

from common import Issues, Sheet, where_of

FUNCTIONS = {
    "met", "near", "talked", "chose", "acted", "fighting", "tie", "saw", "asleep", "has", "key",
    "equipped", "gifted", "ever_talked", "ever_chose", "ends", "count", "rel",
}
COLUMN_WORDS = {("stat", "phil_wake"): {"reset"}}  # 칸 전용 표기 (4.17)
SKIP_ARG = {("chose", 1), ("ever_chose", 1)}  # 선택지 이름 — dialogues.py가 대화의 *이름과 맞춰 봄 (G3a)
KEYWORDS = {"time", "loop", "self", "target", "true", "false", "TRUE", "FALSE"}
STATE_VALUES = {
    "place", "node", "moving", "talking", "action", "joined", "shown", "fighting", "sleeping",
    "fail", "fail_node", "fail_time", "fail_who", "active", "state",
}
BUILTIN_ACTIONS = {"trade", "trade_closed", "steal", "steal_caught", "slip", "box_take", "box_put", "eavesdrop", "drop"}
FAIL_CODES = {
    "late", "expired", "overtime", "locked", "absent", "busy", "refused", "timeout", "far",
    "cancelled", "no_key", "lost", "fled", "no_item", "full", "occupied", "overheard",
}
END_KEYS = {"reason", "time", "sleep", "ending"}
END_REASONS = {"none", "rewound", "died", "suicide", "slept", "passed_out", "stayed_up"}
TOKEN_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*|\d+|\s+|.")
OPERATOR_CHARS = set("=!<>&|()+-*/,?:~%")
DLG_FAIL_RE = re.compile(r"->fail:([a-z0-9_]+)")


class Names:
    """식에 올 수 있는 이름 모음."""

    def __init__(self, sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], labels: Set[str]) -> None:
        self.loop_vars: Set[str] = set()
        self.mem_vars: Set[str] = set()
        for r in sheets["variable"].out_rows:
            (self.mem_vars if r.get("scope") == "mem" else self.loop_vars).add(str(r["id"]))
        self.stats = {str(r["id"]) for r in sheets["stat"].out_rows}
        self.stats |= {k for k in sheets["npc_stat"].keys if k != "id" and not k.startswith("_")}
        self.ids: Set[str] = set()
        for table in ("character", "event", "place", "item", "shop", "container", "spot"):
            self.ids |= ids.get(table, set())
        self.dialogues = ids.get("dialogue", set())
        self.labels = labels
        self.actions = ids.get("action", set()) | ids.get("player_action", set()) | BUILTIN_ACTIONS
        self.enums: Set[str] = set(END_REASONS) | FAIL_CODES
        for sheet in sheets.values():
            for t in sheet.types:
                if t.startswith("enum:"):
                    self.enums.update(t[5:].split("|"))
            if sheet.kind == "dialogue":
                for _, ctl in sheet.values("ctl"):
                    self.enums.update(DLG_FAIL_RE.findall(ctl))
        self.ids |= ids.get("ending", set())  # end.ending == true_end (4.17)
        self.bare = (self.loop_vars | self.ids | self.dialogues | self.labels | self.actions
                     | self.enums | self.stats | KEYWORDS)


def check_cell(text: str, where: str, names: Names, issues: Issues, used: Set[str],
               extra: Set[str]) -> None:
    """식 한 칸. 쓰인 이름은 used에 모음 (label 참조 · 변수 사용 보고)."""
    depth = 0
    calls: List[List[object]] = []  # [함수 이름, 인자 번호] — 괄호마다
    tokens = [t for t in TOKEN_RE.findall(text) if not t.isspace()]
    for i, tok in enumerate(tokens):
        if tok == "(":
            prev = tokens[i - 1] if i > 0 else ""
            calls.append([prev if prev in FUNCTIONS else "", 0])
            depth += 1
            continue
        if tok == ")":
            depth -= 1
            if depth < 0:
                issues.error(where, f"닫는 괄호가 많음: {text!r}")
                return
            calls.pop()
            continue
        if tok == ",":
            if calls:
                calls[-1][1] = int(str(calls[-1][1])) + 1
            continue
        if tok.isdigit():
            continue
        if not (tok[0].isalpha() or tok[0] == "_"):
            if tok not in OPERATOR_CHARS:
                issues.error(where, f"식에 쓸 수 없는 글자 {tok!r}: {text!r}")
            continue
        if calls and (str(calls[-1][0]), calls[-1][1]) in SKIP_ARG:
            continue
        nxt = tokens[i + 1] if i + 1 < len(tokens) else ""
        if nxt == "(":
            if tok not in FUNCTIONS:
                issues.error(where, f"없는 함수 {tok}() (4.5)")
            continue
        used.add(tok)
        if tok in extra:
            continue
        _check_name(tok, where, names, issues)
    if depth != 0:
        issues.error(where, f"괄호 짝이 맞지 않음: {text!r}")


def _check_name(tok: str, where: str, names: Names, issues: Issues) -> None:
    if "." in tok:
        head, rest = tok.split(".", 1)
        if head == "cfg":
            return  # D1 check_cfg가 봄
        if head == "mem":
            if rest in names.mem_vars:
                return
            hint = " — 그날 변수라 mem. 없이 씀" if rest in names.loop_vars else ""
            issues.error(where, f"정의 안 된 기억 mem.{rest} (4.18){hint}")
            return
        if head == "end":
            if rest in END_KEYS or rest in names.stats:
                return
            issues.error(where, f"없는 지난 루프 값 end.{rest} (4.17)")
            return
        if head in ("self", "target") or head in names.ids:
            if rest in STATE_VALUES or rest in names.stats:
                return
            issues.error(where, f"{head}.{rest} — 상태값·스탯이 아님 (4.5 · 4.17)")
            return
        issues.error(where, f"모르는 이름 {tok} (4.5)")
        return
    if tok in names.bare:
        return
    if tok in names.mem_vars:
        issues.error(where, f"기억 변수 {tok}에 mem. 빠짐 (4.18)")
        return
    issues.error(where, f"모르는 이름 {tok} — 변수·id·label·enum 값이 아님 (4.5)")


def check_exprs(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], labels: Set[str],
                issues: Issues) -> Set[str]:
    """모든 시트의 expr 칸 (tpl은 펼친 루틴에서 봄). 쓰인 이름 모음을 돌려줌."""
    names = Names(sheets, ids, labels)
    used: Set[str] = set()
    for sheet in sheets.values():
        if sheet.name == "tpl":
            continue
        expr_keys = [k for k, t in zip(sheet.keys, sheet.types) if t == "expr" and not k.startswith("_")]
        for r in sheet.out_rows:
            for key in expr_keys:
                val = r.get(key)
                if isinstance(val, str):
                    check_cell(val, where_of(sheet.name, r, key), names, issues, used,
                               COLUMN_WORDS.get((sheet.name, key), set()))
    return used



# ── 식 다시 쓰기 (G2 · A안): Godot Expression이 바로 실행하는 모양 ──
# 입력 이름: time · loop · me(루틴 주인) · tgt(행동 대상) / 나머지는 평가기 메서드
COND_KEYS = {"cond", "start", "cancel", "goal", "unlock_cond"}  # 순수 조건식 칸 (expr 타입일 때만)
REWRITE_TOKEN_RE = re.compile(r'"[^"]*"|' + TOKEN_RE.pattern)
PLACE_CMP_RE = re.compile(r"\b(self|target|[a-z0-9_]+)\.place\s*(==|!=)\s*([a-z0-9_]+)\b")


def rewrite(text: str, names: Names) -> str:
    """조건식 → Expression 식. 이름 종류는 Names로 판단 (check_cell을 통과한 식만)."""
    def place_cmp(m: "re.Match[str]") -> str:
        who = {"self": "me", "target": "tgt"}.get(m.group(1), f'"{m.group(1)}"')
        call = f'at({who}, "{m.group(3)}")'
        return call if m.group(2) == "==" else f"!{call}"

    text = PLACE_CMP_RE.sub(place_cmp, text)
    out: List[str] = []
    tokens = REWRITE_TOKEN_RE.findall(text)
    for i, tok in enumerate(tokens):
        if tok.startswith('"') or not (tok[0].isalpha() or tok[0] == "_"):
            out.append(tok)  # 이미 만든 문자열 · 숫자 · 연산자
            continue
        j = i + 1
        while j < len(tokens) and tokens[j].isspace():
            j += 1
        if (j < len(tokens) and tokens[j] == "(") or tok in ("me", "tgt"):
            out.append(tok)  # 함수 · 입력 이름
            continue
        if "." in tok:
            head, rest = tok.split(".", 1)
            if head == "mem":
                out.append(f'mem("{rest}")')
            elif head == "cfg":
                out.append(f'cfg("{rest}")')
            elif head == "end":
                out.append(f'endv("{rest}")')
            else:
                who = {"self": "me", "target": "tgt"}.get(head, f'"{head}"')
                out.append(f'v({who}, "{rest}")')
            continue
        if tok in ("time", "loop"):
            out.append(tok)
        elif tok == "self":
            out.append("me")
        elif tok == "target":
            out.append("tgt")
        elif tok in ("true", "TRUE"):
            out.append("true")
        elif tok in ("false", "FALSE"):
            out.append("false")
        elif tok in names.loop_vars:
            out.append(f'day("{tok}")')
        else:
            out.append(f'"{tok}"')  # id · label · enum 값 · 행동 · 대화 id · 스탯 · 선택지
    return "".join(out)


def add_rewrites(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], labels: Set[str]) -> int:
    """조건식 칸마다 '칸_x'를 더함 (원래 식은 오류 메시지용으로 그대로). 다시 쓴 칸 수를 돌려줌."""
    names = Names(sheets, ids, labels)
    count = 0
    for sheet in sheets.values():
        if sheet.name == "tpl":
            continue
        keys = [k for k, t in zip(sheet.keys, sheet.types) if t == "expr" and k in COND_KEYS]
        for r in sheet.out_rows:
            for key in keys:
                val = r.get(key)
                if isinstance(val, str):
                    r[key + "_x"] = rewrite(val, names)
                    count += 1
    return count
