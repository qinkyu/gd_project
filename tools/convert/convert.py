#!/usr/bin/env python3
"""CSV → 실행용 JSON 변환 (G1a: 값 변환 + 부록 D1 검사).

- 원본 폴더: 지금은 csv_edited/ (시트 시스템을 만든 뒤 csv/로 바꿈 — SOURCE_DIR 한 곳만 고치면 됨)
- 출력 폴더: game/data/ (생성물 · 직접 수정 금지)
- Python 3.9 표준 라이브러리만 사용
- 규칙: md/system.md 1장(시트 형식)·부록 D(검사) · 진행: md/godot.md 5장

결과
- 오류: game/data/를 건드리지 않고 시트·줄·열을 출력, 종료 코드 1
- 경고: 출력만 하고 변환은 함
- 보고: tools/convert/report/ (커밋하지 않음)
"""
import argparse
import csv
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Dict, List, Optional, Set, Tuple

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "csv_edited"  # 시트 시스템 뒤 ROOT / "csv"
OUT_DIR = ROOT / "game" / "data"
REPORT_DIR = ROOT / "tools" / "convert" / "report"

# 접두사 없이 이름 그대로인 표 시트 (ET1-2 — 이 밖의 이름은 아래 패턴에 맞아야 함)
TABLE_SHEETS = {
    "action", "character", "config", "container", "cutscene", "ending", "event",
    "item", "item_init", "npc_stat", "place", "place_link", "player_action", "rail",
    "relation", "shop", "shop_item", "spot", "stat", "stat_mod", "tpl", "variable",
}
PATTERNS: List[Tuple[str, "re.Pattern[str]"]] = [
    ("trigger", re.compile(r"^(npc|event)_(\d{3})_trg$")),
    ("routine", re.compile(r"^(npc|event)_(\d{3})$")),
    ("dialogue", re.compile(r"^dlg_(e?)(\d{3})(_[a-z0-9_]+)?$")),
]
# 모든 테이블을 통틀어 id 중복 금지 (1.3)
GLOBAL_ID_TABLES = ["character", "event", "place", "item", "shop", "container"]
# 행을 묶어 찾아보기표를 만드는 시트: 시트 → (묶는 열, JSON 키)
GROUPED = {"dialogue": ("dlg", "dialogues"), "rail": ("rail", "rails"), "cutscene": ("cut", "cutscenes")}

TIME_RE = re.compile(r"^(!?)(\d{1,2}):(\d{2})$")
EXPR_TIME_RE = re.compile(r"(?<![\w.:])(\d{1,2}):(\d{2})(?![\w:])")
CFG_RE = re.compile(r"\bcfg\.([a-z0-9_]+)")
CFG_ASSIGN_RE = re.compile(r"\bcfg\.[a-z0-9_]+\s*(=(?!=)|\+=|-=)")
ID_RE = re.compile(r"^[a-z0-9_]+$")
PLACEHOLDER_RE = re.compile(r"\{[a-z0-9_.]+\}")  # tpl 본문의 {x}·{self.x} (4.16)
AUTHOR_ACTIONS = {"tpl"}  # 작성용 행동 — 변환 때 펼쳐져 data/에는 남지 않음 (TP7)
GAME_SCRIPTS = ROOT / "game" / "scripts"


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
        self.out_rows: List[Dict[str, object]] = []

    def col(self, key: str) -> int:
        return self.keys.index(key) if key in self.keys else -1

    def values(self, key: str) -> List[Tuple[int, str]]:
        i = self.col(key)
        return [] if i < 0 else [(line, cells[i]) for line, cells in self.rows if cells[i] != ""]


def sheet_kind(name: str) -> Optional[str]:
    if name in TABLE_SHEETS:
        return "table"
    for kind, pat in PATTERNS:
        if pat.match(name):
            return kind
    return None


def read_sheet(path: Path, issues: Issues) -> Optional[Sheet]:
    name = path.stem
    kind = sheet_kind(name)
    if kind is None:
        issues.error(name, "시트 이름 접두사가 규칙에 없음 (ET1-2)")
        return None
    with path.open(encoding="utf-8", newline="") as f:
        table = list(csv.reader(f))
    if len(table) < 3:
        issues.error(name, "헤더 3행(키·타입·설명)이 없음 (1.2)")
        return None
    keys, types = table[0], table[1]
    if len(keys) != len(types):
        issues.error(name, "1행 키와 2행 타입의 열 수가 다름")
        return None
    rows: List[Tuple[int, List[str]]] = []
    for idx, cells in enumerate(table[3:], start=4):
        if len(cells) != len(keys):
            issues.error(f"{name}:{idx}", f"열 수 {len(cells)} ≠ 헤더 {len(keys)}")
            continue
        cells = [c.strip() for c in cells]
        if cells and cells[0].startswith("#"):
            continue  # 주석 행
        if all(c == "" for i, c in enumerate(cells) if not keys[i].startswith("_")):
            continue  # 메모만 있거나 빈 행
        rows.append((idx, cells))
    return Sheet(name, kind, keys, types, rows)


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


def convert_rows(sheet: Sheet, issues: Issues) -> None:
    """칸 값을 타입대로 바꿔 out_rows에 담음. 빈 칸·메모 열은 키를 뺌."""
    for line, cells in sheet.rows:
        row: Dict[str, object] = {"_line": line}
        row_type = cells[sheet.col("type")] if sheet.name == "config" else ""
        for key, t, raw in zip(sheet.keys, sheet.types, cells):
            if key.startswith("_") or raw == "":
                continue
            where = f"{sheet.name}:{line} {key}"
            if sheet.name == "tpl" and PLACEHOLDER_RE.search(raw):
                row[key] = raw  # 펼친 뒤 검사 (G1b)
                continue
            if sheet.name == "config" and key == "value":
                t = row_type  # config 값은 그 행의 type 칸을 따름 (1.5)
            if t == "time" and raw.startswith("!"):
                row[key + "_force"] = True
            row[key] = convert_value(t, raw, where, issues)
        sheet.out_rows.append(row)


def collect_ids(sheets: Dict[str, Sheet], issues: Issues) -> Dict[str, Set[str]]:
    """참조 대상별 id 모음 + id·sheet_num 중복 검사 (D1)."""
    ids: Dict[str, Set[str]] = {}
    for sheet in sheets.values():
        if sheet.kind != "table" or sheet.col("id") < 0:
            continue
        seen: Dict[str, int] = {}
        for line, val in sheet.values("id"):
            if not ID_RE.match(val):
                issues.error(f"{sheet.name}:{line} id", f"영문 소문자·숫자·_만 씀 (1.3): {val!r}")
            if val in seen:
                issues.error(f"{sheet.name}:{line} id", f"id 중복 {val!r} (앞 {seen[val]}줄)")
            seen[val] = line
        ids[sheet.name] = set(seen)
        nums: Dict[int, int] = {}
        for line, val in sheet.values("sheet_num"):
            if not val.isdigit():
                continue  # 타입 오류는 convert_value가 냄
            n = int(val)
            if n > 999:
                issues.error(f"{sheet.name}:{line} sheet_num", f"999 초과 {n} (SN3)")
            if n in nums:
                issues.error(f"{sheet.name}:{line} sheet_num", f"sheet_num 중복 {n} (앞 {nums[n]}줄 · ET1-5)")
            nums[n] = line
    # 전역 중복 (1.3)
    owner: Dict[str, str] = {}
    for table in GLOBAL_ID_TABLES:
        for val in sorted(ids.get(table, set())):
            if val in owner:
                issues.error(table, f"id {val!r}가 {owner[val]}에도 있음 (전역 중복 금지 1.3)")
            owner[val] = table
    # 대사·bark id = 대사 시트의 dlg 칸
    dlg_seen: Dict[str, str] = {}
    for sheet in sheets.values():
        if sheet.kind != "dialogue":
            continue
        for line, val in sheet.values("dlg"):
            where = f"{sheet.name}:{line}"
            if val in dlg_seen:
                issues.error(f"{where} dlg", f"대화 id 중복 {val!r} (앞 {dlg_seen[val]})")
            dlg_seen[val] = where
    ids["dialogue"] = set(dlg_seen)
    ids["bark"] = ids["dialogue"]
    return ids


def check_refs(sheets: Dict[str, Sheet], ids: Dict[str, Set[str]], issues: Issues) -> None:
    """ref: 값이 대상 테이블에 있는지 (D1). ref:label은 G1b(tpl 펼친 뒤)."""
    for sheet in sheets.values():
        for key, t in zip(sheet.keys, sheet.types):
            if not t.startswith("ref:") or key.startswith("_"):
                continue
            target = t[4:]
            if target == "label":
                continue
            pool = ids.get(target)
            if pool is None:
                issues.error(f"{sheet.name} {key}", f"참조 대상 테이블 {target!r}이 없음")
                continue
            for line, val in sheet.values(key):
                if sheet.name == "tpl" and PLACEHOLDER_RE.search(val):
                    continue  # 펼친 뒤 검사 (G1b)
                if target == "action" and val in AUTHOR_ACTIONS:
                    continue
                if val not in pool and not (sheet.name == "cutscene" and key == "speaker" and val == "narr"):
                    issues.error(f"{sheet.name}:{line} {key}", f"{t}에 없는 값 {val!r}")


def check_sheet_pairs(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """sheet_num마다 루틴 시트가 정확히 하나 · 짝 없는 시트 (ET1-3 · TR1-3)."""
    for table, prefix in (("character", "npc"), ("event", "event")):
        tab = sheets.get(table)
        if tab is None:
            issues.error(table, "시트가 없음")
            continue
        kind_i = tab.col("kind")
        expected: Dict[str, int] = {}
        for line, cells in tab.rows:
            num = cells[tab.col("sheet_num")]
            if table == "character" and kind_i >= 0 and cells[kind_i] == "player":
                continue  # 필은 루틴 시트 없음 (ET1-3)
            if not num.isdigit():
                issues.error(f"{table}:{line} sheet_num", "루틴 시트 번호가 비어 있음 (ET1-3)")
                continue
            expected[f"{prefix}_{int(num):03d}"] = line
        for name, line in expected.items():
            if name not in sheets:
                issues.error(f"{table}:{line}", f"루틴 시트 {name}이 없음 (ET1-3)")
        for name, sheet in sheets.items():
            if sheet.kind == "routine" and name.startswith(prefix + "_") and name not in expected:
                issues.error(name, f"{table}.csv에 짝이 되는 sheet_num 행이 없음 (ET1-3)")
    for name, sheet in sheets.items():
        if sheet.kind == "trigger" and name[:-4] not in sheets:
            issues.error(name, f"짝 루틴 시트 {name[:-4]}가 없음 (TR1-3)")


def check_cfg(sheets: Dict[str, Sheet], issues: Issues) -> None:
    """정의 안 된 cfg. / cfg.를 바꿈 → 오류, 아무도 안 쓰는 상수 → 경고 (CF2 · CF5)."""
    defined = {val for _, val in sheets["config"].values("id")}
    used: Set[str] = set()
    for sheet in sheets.values():
        if sheet.name == "config":
            continue
        act_i, tgt_i = sheet.col("action"), sheet.col("target")
        for line, cells in sheet.rows:
            for key, raw in zip(sheet.keys, cells):
                if key.startswith("_") or "cfg." not in raw:
                    continue
                where = f"{sheet.name}:{line} {key}"
                for name in CFG_RE.findall(raw):
                    used.add(name)
                    if name not in defined:
                        issues.error(where, f"정의 안 된 cfg.{name} (CF5)")
                if CFG_ASSIGN_RE.search(raw):
                    issues.error(where, "cfg.는 읽기만 함 (CF2)")
            if act_i >= 0 and tgt_i >= 0 and cells[act_i] == "set" and cells[tgt_i].startswith("cfg."):
                issues.error(f"{sheet.name}:{line} target", "cfg.를 set으로 바꿈 (CF2)")
    # 게임 코드가 읽는 상수도 쓴 것으로 셈 (Data.cfg_int("이름") 등)
    for gd in GAME_SCRIPTS.rglob("*.gd"):
        used.update(re.findall(r'cfg_(?:int|float|bool|time)\("([a-z0-9_]+)"\)', gd.read_text(encoding="utf-8")))
    for name in sorted(defined - used):
        issues.warn(f"config {name}", "아무도 안 쓰는 상수 (CF5)")


def build_output(sheet: Sheet) -> Dict[str, object]:
    kind = sheet.kind if sheet.kind != "table" else sheet.name if sheet.name in GROUPED else "table"
    out: Dict[str, object] = {"sheet": sheet.name, "kind": kind}
    out["columns"] = {k: t for k, t in zip(sheet.keys, sheet.types) if not k.startswith("_")}
    group = GROUPED.get(sheet.kind) or GROUPED.get(sheet.name)
    if group:
        col, out_key = group
        index: Dict[str, List[int]] = {}
        current = ""
        for i, row in enumerate(sheet.out_rows):
            val = row.get(col)
            if isinstance(val, str) and val != "" and val != current:
                current = val
                index.setdefault(val, [i, i + 1])
            if current:
                index[current][1] = i + 1
        out[out_key] = index
    out["rows"] = sheet.out_rows
    return out


def dump(out: Dict[str, object]) -> str:
    """행 하나 = 한 줄 (diff가 행 단위로 보이게)."""
    head = {k: v for k, v in out.items() if k != "rows"}
    lines = ["{"]
    for k, v in head.items():
        lines.append(f"  {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)},")
    rows = out["rows"]
    assert isinstance(rows, list)
    lines.append('  "rows": [')
    for i, row in enumerate(rows):
        comma = "," if i < len(rows) - 1 else ""
        lines.append("    " + json.dumps(row, ensure_ascii=False) + comma)
    lines.append("  ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="CSV → game/data JSON 변환")
    parser.add_argument("--src", type=Path, default=SOURCE_DIR, help="원본 CSV 폴더")
    parser.add_argument("--out", type=Path, default=OUT_DIR, help="출력 JSON 폴더")
    parser.add_argument("--verbose", action="store_true", help="경고를 모두 출력")
    parser.add_argument("--check", action="store_true", help="검사만 하고 파일은 쓰지 않음")
    args = parser.parse_args()

    issues = Issues()
    sheets: Dict[str, Sheet] = {}
    for path in sorted(args.src.glob("*.csv")):
        sheet = read_sheet(path, issues)
        if sheet:
            sheets[sheet.name] = sheet
    for sheet in sheets.values():
        convert_rows(sheet, issues)
    ids = collect_ids(sheets, issues)
    check_refs(sheets, ids, issues)
    check_sheet_pairs(sheets, issues)
    check_cfg(sheets, issues)

    if args.verbose or len(issues.warnings) <= 10:
        for w in issues.warnings:
            print(f"경고: {w}")
    for e in issues.errors:
        print(f"오류: {e}")
    total_rows = sum(len(s.out_rows) for s in sheets.values())
    print(f"원본 {args.src.name} · 시트 {len(sheets)}개 · 행 {total_rows}개 · 오류 {len(issues.errors)} · 경고 {len(issues.warnings)} (목록 tools/convert/report/convert.md)")

    REPORT_DIR.mkdir(parents=True, exist_ok=True)
    report = ["# 변환 보고", "", f"- 시트 {len(sheets)} · 행 {total_rows}", ""]
    report += ["## 오류", ""] + [f"- {e}" for e in issues.errors] + ["", "## 경고", ""] + [f"- {w}" for w in issues.warnings]
    (REPORT_DIR / "convert.md").write_text("\n".join(report) + "\n", encoding="utf-8")

    if issues.errors:
        print("오류가 있어 game/data/를 바꾸지 않음")
        return 1
    if args.check:
        return 0

    args.out.mkdir(parents=True, exist_ok=True)
    for old in args.out.glob("*.json"):
        old.unlink()
    digest = hashlib.sha256()
    manifest_sheets: List[Dict[str, object]] = []
    for name in sorted(sheets):
        text = dump(build_output(sheets[name]))
        (args.out / f"{name}.json").write_text(text, encoding="utf-8")
        digest.update(text.encode("utf-8"))
        manifest_sheets.append({"sheet": name, "kind": sheets[name].kind, "rows": len(sheets[name].out_rows)})
    manifest = {"source": args.src.name, "data_hash": digest.hexdigest()[:16], "sheets": manifest_sheets}
    (args.out / "_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"출력 {args.out.relative_to(ROOT)} · JSON {len(sheets)}개 + _manifest.json · 해시 {manifest['data_hash']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
