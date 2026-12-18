"""하루 검증 (G2c) — 루틴 메모의 "HH:MM 도착"과 시뮬레이션 도착 기록을 비교.

쓰는 법:
  Godot --headless --path game res://tests/test_sim.tscn -- --dump   (도착 기록 arrivals_idle·arrivals_follow.txt)
  python3 tools/verify/compare_day.py                                 (보고서 tools/verify/report/day.md)

- 메모: csv_edited/npc_*·event_*의 _note 칸의 "HH:MM 도착" — 갈래별로 여럿이면 실제와 가장 가까운 것 (줄 번호는 변환기와 같은 방식)
- 도착 기록: "HH:MM 인물 장소 @시트:줄" — 줄 = 그때 실행 중인 행
- 그 줄의 도착 중 행의 목적지(target)에 닿은 첫 도착 → 없으면 그 줄의 마지막 도착
- ±1분 = 맞음 (TR13 처리 순서 차이) · 2분 이상 = 차이 · 도착 기록이 없으면 "실행 안 됨"
표준 라이브러리만 (Python 3.9).
"""
import argparse
import re
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "convert"))
from common import Issues  # noqa: E402
from convert import read_sheet  # noqa: E402

GODOT_USER = Path.home() / "Library/Application Support/Godot/app_userdata/Punxsutawney"
NOTE_RE = re.compile(r"(\d{1,2}):(\d{2})\s*도착")
ROUTINE_RE = re.compile(r"^(npc|event)_\d{3}$")
TOLERANCE = 1

Expect = Tuple[str, int, str, str, List[int], str]  # 시트, 줄, 행동, 목적지, 메모 분들, 메모


def clock(m: int) -> str:
    return "%02d:%02d" % (m // 60, m % 60)


def load_expectations(src: Path) -> List[Expect]:
    issues = Issues()
    out: List[Expect] = []
    for path in sorted(src.glob("*.csv")):
        if not ROUTINE_RE.match(path.stem):
            continue
        sheet = read_sheet(path, issues)
        if sheet is None:
            continue
        ci = {k: sheet.col(k) for k in ("action", "target", "_note")}
        for line, cells in sheet.rows:
            note = cells[ci["_note"]] if ci["_note"] >= 0 else ""
            minutes = [int(h) * 60 + int(mm) for h, mm in NOTE_RE.findall(note)]
            if minutes:
                out.append((sheet.name, line, cells[ci["action"]], cells[ci["target"]], minutes, note))
    return out


def load_arrivals(path: Path) -> Dict[Tuple[str, int], List[Tuple[int, str, str]]]:
    """(시트, 줄) → [(분, 인물, 장소)]."""
    out: Dict[Tuple[str, int], List[Tuple[int, str, str]]] = {}
    for raw in path.read_text(encoding="utf-8").splitlines():
        parts = raw.split(" ")
        if len(parts) < 4 or not parts[3].startswith("@"):
            continue
        sheet, _, line = parts[3][1:].partition(":")
        if not line.isdigit():
            continue
        h, mm = parts[0].split(":")
        out.setdefault((sheet, int(line)), []).append((int(h) * 60 + int(mm), parts[1], parts[2]))
    return out


def actual_of(exp: Expect, arrivals: Dict[Tuple[str, int], List[Tuple[int, str, str]]]) -> Optional[Tuple[int, str]]:
    found = arrivals.get((exp[0], exp[1]), [])
    if not found:
        return None
    for minute, _, place in found:
        if place == exp[3]:
            return minute, place
    return found[-1][0], found[-1][2]


def compare(exps: List[Expect], arrivals: Dict[Tuple[str, int], List[Tuple[int, str, str]]],
            visited: set) -> Tuple[List[str], Dict[str, int]]:
    rows: List[str] = []
    counts = {"맞음": 0, "차이": 0, "갈래 안 탐": 0, "도착 기록 없음": 0}
    diffs: List[Tuple[int, str]] = []
    missing: List[str] = []
    no_arrival: List[str] = []
    for exp in exps:
        got = actual_of(exp, arrivals)
        note = exp[5].replace("|", "/")[:70]
        if got is None:
            line = f"| {exp[0]}:{exp[1]} | {exp[2]} {exp[3]} | {'/'.join(clock(m) for m in exp[4])} | {note} |"
            if f"{exp[0]}:{exp[1]}" in visited:
                counts["도착 기록 없음"] += 1
                no_arrival.append(line)
            else:
                counts["갈래 안 탐"] += 1
                missing.append(line)
            continue
        want = min(exp[4], key=lambda m: abs(got[0] - m))
        d = got[0] - want
        if abs(d) <= TOLERANCE:
            counts["맞음"] += 1
            continue
        counts["차이"] += 1
        diffs.append((abs(d), f"| {exp[0]}:{exp[1]} | {exp[2]} {exp[3]} | {clock(want)} | {clock(got[0])} {got[1]} | {d:+d} | {note} |"))
    rows.append(" · ".join(f"{k} {v}" for k, v in counts.items()))
    rows += ["", "### 차이 (2분 이상 · 큰 순서)", "", "| 행 | 행동 | 메모 | 실제 | 차이(분) | 메모 내용 |", "|---|---|---|---|---|---|"]
    rows += [r for _, r in sorted(diffs, key=lambda x: -x[0])]
    rows += ["", "### 실행했지만 도착 기록 없음 (이미 그 자리 · 이동 행이 아님 · 막힘)", "", "| 행 | 행동 | 메모 | 메모 내용 |", "|---|---|---|---|"]
    rows += no_arrival
    rows += ["", "### 갈래 안 탐 (그 하루에 시작하지 않은 행)", "", "| 행 | 행동 | 메모 | 메모 내용 |", "|---|---|---|---|"]
    rows += missing
    return rows, counts


def main() -> int:
    parser = argparse.ArgumentParser(description="루틴 메모 도착 시각 ↔ 시뮬레이션 도착 비교")
    parser.add_argument("--src", type=Path, default=ROOT / "csv_edited")
    parser.add_argument("--dir", type=Path, default=GODOT_USER, help="arrivals_*.txt가 있는 폴더")
    parser.add_argument("--out", type=Path, default=ROOT / "tools" / "verify" / "report" / "day.md")
    args = parser.parse_args()
    exps = load_expectations(args.src)
    report = ["# 하루 검증 — 메모 \"HH:MM 도착\" ↔ 시뮬레이션", "", f"- 메모 {len(exps)}개 · ±{TOLERANCE}분 = 맞음", ""]
    for mode, label in (("idle", "가만히 있는 필 (숙소1)"), ("follow", "따르는 필 (식당에서 시작)")):
        path = args.dir / f"arrivals_{mode}.txt"
        if not path.exists():
            print(f"도착 기록 없음: {path} — test_sim을 -- --dump로 먼저 실행")
            return 1
        vpath = args.dir / f"visited_{mode}.txt"
        visited = set(vpath.read_text(encoding="utf-8").split()) if vpath.exists() else set()
        rows, counts = compare(exps, load_arrivals(path), visited)
        report += [f"## {label}", ""] + rows + [""]
        print(f"{label}: 메모 {len(exps)}개 — " + " · ".join(f"{k} {v}" for k, v in counts.items()))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text("\n".join(report) + "\n", encoding="utf-8")
    print(f"보고서 {args.out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
