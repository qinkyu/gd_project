#!/usr/bin/env python3
"""CSV → 실행용 JSON 변환 (G1a 값 변환·D1 · G1b 루틴 처리·D2 이름·D3 label·D4·D5).

- 원본 폴더: 지금은 csv_edited/ (시트 시스템을 만든 뒤 csv/로 바꿈 — SOURCE_DIR 한 곳만 고치면 됨)
- 출력 폴더: game/data/ (생성물 · 직접 수정 금지)
- Python 3.9 표준 라이브러리만 사용
- 규칙: md/system.md 1장(시트 형식)·부록 D(검사) · 진행: md/godot.md 5장
- 모듈: common.py(시트·값 변환) · routines.py(tpl·label·트리거) · exprs.py(식 이름) · checks.py(D2·D3) · dialogues.py(대사 흐름·D10) · rails.py(레일 D11·컷신 D12)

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

from common import ID_RE, PLACEHOLDER_RE, Issues, Sheet, set_cell
from checks import check_all
from dialogues import add_dialogue_rewrites, check_dialogues, check_effect_shapes
from exprs import Names, add_rewrites, check_exprs, rewrite
from rails import add_effect_rewrites, add_item_rewrites, add_wake_rewrites, check_cutscenes, check_effects, check_rails
from routines import process_routines

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "csv_edited"  # 시트 시스템 뒤 ROOT / "csv"
OUT_DIR = ROOT / "game" / "data"
LAYOUT_SRC = ROOT / "map" / "layout.json"  # 마을 배치 (편집기가 씀)
LAYOUT_OUT = "_layout.json"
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

CFG_RE = re.compile(r"\bcfg\.([a-z0-9_]+)")
CFG_ASSIGN_RE = re.compile(r"\bcfg\.[a-z0-9_]+\s*(=(?!=)|\+=|-=)")
AUTHOR_ACTIONS = {"tpl"}  # 작성용 행동 — 변환 때 펼쳐져 data/에는 남지 않음 (TP7)
AUTHOR_SHEETS = {"tpl"}  # 작성용 시트 — JSON으로 내보내지 않음 (TP7)
GAME_SCRIPTS = ROOT / "game" / "scripts"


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
            set_cell(row, key, t, raw, where, issues)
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


def rail_gate_labels(sheets: Dict[str, Sheet]) -> Set[str]:
    """rail.csv gate 칸(인물:label|…)이 가리키는 label (D3 미사용 경고에서 뺌 · 있는지 검사는 rails.py D11)."""
    found: Set[str] = set()
    for _, val in sheets["rail"].values("gate"):
        for part in val.split("|"):
            if ":" in part:
                found.add(part.split(":", 1)[1].strip())
    return found


def check_unused_labels(sheets: Dict[str, Sheet], referenced: Set[str], issues: Issues) -> None:
    """아무도 가리키지 않는 label → 경고 (4.6 · D3). 묶음 안 label(#)은 뺌."""
    for sheet in sheets.values():
        labels = sheet.extra.get("labels", {})
        if not isinstance(labels, dict):
            continue
        for label, i in labels.items():
            if "#" not in label and label not in referenced:
                row = sheet.out_rows[i] if i < len(sheet.out_rows) else {}
                issues.warn(f"{sheet.name}:{row.get('_line', '?')} label", f"아무도 가리키지 않는 label {label!r} (4.6)")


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
    out.update(sheet.extra)  # 루틴 labels 등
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
    tpl_report: List[str] = []
    refs = process_routines(sheets, ids, issues, tpl_report)
    all_labels: Set[str] = set()
    for sheet in sheets.values():
        labels = sheet.extra.get("labels", {})
        if isinstance(labels, dict):
            all_labels.update(k for k in labels if "#" not in k)
    used = check_exprs(sheets, ids, all_labels, issues)
    check_all(sheets, ids, issues)
    check_dialogues(sheets, ids, issues)
    check_effect_shapes(sheets, issues)
    rail_report: List[str] = ["# 레일·컷신 보고 (D11 · D12)", ""]
    check_rails(sheets, ids, issues, rail_report)
    check_effects(sheets, issues)
    check_cutscenes(sheets, issues, rail_report)
    check_unused_labels(sheets, refs | used | rail_gate_labels(sheets), issues)
    rewritten = add_rewrites(sheets, ids, all_labels) if not issues.errors else 0
    if not issues.errors:
        names = Names(sheets, ids, all_labels)
        rewritten += add_dialogue_rewrites(sheets, lambda text: rewrite(text, names))
        rewritten += add_effect_rewrites(sheets, lambda text: rewrite(text, names))
        rewritten += add_wake_rewrites(sheets, lambda text: rewrite(text, names), issues)
        rewritten += add_item_rewrites(sheets, lambda text: rewrite(text, names), issues)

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
    tpl_text = ["# 묶음 펼친 결과 (TP7)", ""] + tpl_report
    (REPORT_DIR / "tpl.md").write_text("\n".join(tpl_text) + "\n", encoding="utf-8")
    (REPORT_DIR / "rail.md").write_text("\n".join(rail_report) + "\n", encoding="utf-8")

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
    out_names = [n for n in sorted(sheets) if n not in AUTHOR_SHEETS]
    for name in out_names:
        built = build_output(sheets[name])
        text = dump(built)
        (args.out / f"{name}.json").write_text(text, encoding="utf-8")
        digest.update(text.encode("utf-8"))
        manifest_sheets.append({"sheet": name, "kind": built["kind"], "rows": len(sheets[name].out_rows)})
    # 마을 배치 (G5a) — map/layout.json을 그대로 복사. 게임이 켤 때 3D 맵을 만듦 · 해시에 넣음
    layout_text = LAYOUT_SRC.read_text(encoding="utf-8")
    (args.out / LAYOUT_OUT).write_text(layout_text, encoding="utf-8")
    digest.update(layout_text.encode("utf-8"))
    manifest = {"source": args.src.name, "data_hash": digest.hexdigest()[:16], "sheets": manifest_sheets, "layout": LAYOUT_OUT}
    (args.out / "_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"출력 {args.out.relative_to(ROOT)} · JSON {len(out_names)}개 + _manifest.json (작성용 {', '.join(sorted(AUTHOR_SHEETS))} 제외) · 해시 {manifest['data_hash']} · 다시 쓴 조건식 {rewritten}칸")
    return 0


if __name__ == "__main__":
    sys.exit(main())
