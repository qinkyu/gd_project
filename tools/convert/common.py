"""변환 공통 — 시트·문제 모음·값 변환 (md/system.md 1.2)."""
import re
from typing import Dict, List, Tuple

TIME_RE = re.compile(r"^(!?)(\d{1,2}):(\d{2})$")
EXPR_TIME_RE = re.compile(r"(?<![\w.:])(\d{1,2}):(\d{2})(?![\w:])")
ID_RE = re.compile(r"^[a-z0-9_]+$")
PLACEHOLDER_RE = re.compile(r"\{([a-z0-9_.]+)\}")  # tpl 본문의 {x}·{self.x} (4.16)

Row = Dict[str, object]


class Issues:
    """오류·경고 모음. 위치는 '시트:줄 열' 형태."""

    def __init__(self) -> None:
        self.errors: List[str] = []
        self.warnings: List[str] = []

    def error(self, where: str, msg: str) -> None:
        self.errors.append(f"{where} — {msg}")

    def warn(self, where: str, msg: str) -> None:
        self.warnings.append(f"{where} — {msg}")


class Sheet:
    """CSV 한 장: 1행 키 · 2행 타입 · 3행 설명 · 4행~ 데이터."""

    def __init__(self, name: str, kind: str, keys: List[str], types: List[str],
                 rows: List[Tuple[int, List[str]]]) -> None:
        self.name = name
        self.kind = kind
        self.keys = keys
        self.types = types
        self.rows = rows  # (CSV 줄 번호, 칸 목록) — 주석 행·빈 행 제외
        self.out_rows: List[Row] = []
        self.extra: Dict[str, object] = {}  # JSON 머리에 더할 찾아보기표 (labels 등)

    def col(self, key: str) -> int:
        return self.keys.index(key) if key in self.keys else -1

    def type_of(self, key: str) -> str:
        i = self.col(key)
        return self.types[i] if i >= 0 else "string"

    def values(self, key: str) -> List[Tuple[int, str]]:
        i = self.col(key)
        return [] if i < 0 else [(line, cells[i]) for line, cells in self.rows if cells[i] != ""]


def where_of(sheet: str, row: Row, key: str = "") -> str:
    """오류 위치 — 묶음에서 펼친 행이면 묶음 이름도."""
    base = f"{sheet}:{row.get('_line', '?')}"
    if "_tpl" in row:
        base += f"({row['_tpl']} tpl:{row.get('_tpl_line', '?')})"
    return f"{base} {key}".rstrip()


def to_minutes(h: str, m: str) -> int:
    return int(h) * 60 + int(m)


def convert_expr(text: str) -> str:
    """조건식 안의 시각 HH:MM → 분. 나머지는 G2(평가기)에서 정함."""
    return EXPR_TIME_RE.sub(lambda mt: str(to_minutes(mt.group(1), mt.group(2))), text)


def convert_value(t: str, raw: str, where: str, issues: Issues) -> object:
    """2행 타입대로 칸 하나를 바꿈. 잘못된 값은 오류를 적고 원래 문자열을 돌려줌."""
    if t == "int":
        if re.fullmatch(r"-?\d+", raw):
            return int(raw)
        issues.error(where, f"int가 아님: {raw!r}")
        return raw
    if t == "float":
        try:
            return float(raw)
        except ValueError:
            issues.error(where, f"float가 아님: {raw!r}")
            return raw
    if t == "bool":
        if raw.upper() in ("TRUE", "FALSE"):
            return raw.upper() == "TRUE"
        issues.error(where, f"bool이 아님 (TRUE/FALSE): {raw!r}")
        return raw
    if t == "time":
        mt = TIME_RE.match(raw)
        if mt and int(mt.group(3)) < 60:
            return to_minutes(mt.group(2), mt.group(3))
        issues.error(where, f"time이 아님 (HH:MM·!HH:MM): {raw!r}")
        return raw
    if t.startswith("enum:"):
        allowed = t[5:].split("|")
        if raw not in allowed:
            issues.error(where, f"enum 값이 아님: {raw!r} (허용 {'|'.join(allowed)})")
        return raw
    if t.startswith("list:"):
        return [v.strip() for v in raw.split("|")]
    if t == "expr":
        return convert_expr(raw)
    return raw  # string · ref:


def set_cell(row: Row, key: str, t: str, raw: str, where: str, issues: Issues) -> None:
    """칸 하나를 행에 넣음 (!시각은 키_force도)."""
    if t == "time" and raw.startswith("!"):
        row[key + "_force"] = True
    row[key] = convert_value(t, raw, where, issues)
