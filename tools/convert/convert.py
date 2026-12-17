#!/usr/bin/env python3
"""CSV → 실행용 JSON 변환 (G0: 뼈대만).

- 원본 폴더: 지금은 csv_edited/ (시트 시스템을 만든 뒤 csv/로 바꿈 — SOURCE_DIR 한 곳만 고치면 됨)
- 출력 폴더: game/data/ (생성물 · 직접 수정 금지)
- Python 3.9 표준 라이브러리만 사용
- 실제 변환·검사는 G1에서 구현 (md/godot.md 3장·5장)
"""
import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "csv_edited"  # 시트 시스템 뒤 ROOT / "csv"
OUT_DIR = ROOT / "game" / "data"


def main() -> int:
    parser = argparse.ArgumentParser(description="CSV → game/data JSON 변환")
    parser.add_argument("--src", type=Path, default=SOURCE_DIR, help="원본 CSV 폴더")
    parser.add_argument("--out", type=Path, default=OUT_DIR, help="출력 JSON 폴더")
    args = parser.parse_args()

    sheets = sorted(args.src.glob("*.csv"))
    print(f"원본 {args.src.relative_to(ROOT)} · 시트 {len(sheets)}개 → 출력 {args.out.relative_to(ROOT)}")
    print("G0: 뼈대만 — 변환은 G1에서 구현")
    return 0


if __name__ == "__main__":
    sys.exit(main())
