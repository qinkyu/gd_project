# Godot 프로젝트 진행

> 큰 순서: **① Godot 프로젝트 진행 → ② CSV 구조 확정 → ③ 시트 시스템(구글 시트) 만들기**
> 지금 단계: **G6 끝 (G6i 게임 디버그 창 2026-12-19) → 모아 둔 고칠 점 한 번에 진행 중 (고침 1 화면 배치 · 고침 2 3D 표시 끝 · 3장 "해 보고 나온 것")**
> Godot 작업을 시작할 때 이 파일부터 읽는다. 게임 규칙은 `md/system.md`에 있고, 여기서는 **규칙 번호만 가리킨다** (같은 내용을 두 곳에 쓰지 않음).

---

## 0. 진행 현황

| 단계 | 내용 | 상태 | 커밋 |
|---|---|---|---|
| G0 | 준비 — `game/` 프로젝트 · 변환 스크립트 뼈대 · 문서 | ✅ 2026-12-17 | `fa1b4f0` |
| G1a | 데이터 — 변환 첫판 · D1 검사 · `DataLoader` · 시험 | ✅ 2026-12-18 | `048fd9e` |
| G1b | 루틴 처리 — `tpl` 펼치기 · label → 행 번호 · D2(일부)·D3·D4(label)·D5 | ✅ 2026-12-18 | `34e19f7` |
| G2a | 시뮬레이션 핵심 — 시계·상태·조건식 평가기·이동·기본 행동·강제 시작 + 디버그 화면 | ✅ 2026-12-18 | `0973536` |
| G2b | 트리거 — jump·call·bark · 우선순위·보류 · return·복귀 이동 · D2·D3 나머지 · 예약어 label | ✅ 2026-12-18 | `c86958d` |
| G2c | 공동 행동 · 필이 대상인 행동 · 하루 검증 (도착 시각 대조 · 결정성) | ✅ 2026-12-18 | `f88547a` · `ffb053a` |
| G3a | 대사 실행기 · D10 검사 · 대화 보기 화면 | ✅ 2026-12-18 | `1b4b875` |
| G3b | 대화를 시뮬레이션에 연결 — `interrupt`·말 걸기·대화 시간·`player_talk`·NPC끼리 `talk` 갈래·효과 | ✅ 2026-12-18 | `1c81b20` |
| G4a | 레일 실행기 · 플레이어 필(`phil_*`) · 루프 넘기기(`GameState`) · D11·D12 · 봇 시험 `test_rail` (idle·ideal 단계 1~4 끝까지 · 5·6은 G6a-2에서 책갈피로 끝까지) | ✅ 2026-12-18 | `751f0c7` |
| G4a 결정 | 레일 단계 06:00 · 끝난 레일 그날 다시 안 켜짐 · hurry 뒤 잠 · `bk001_turn_back` | ✅ 2026-12-18 | `0122fd7` |
| G4b | 텍스트 플레이 화면 — 임시 타이틀 · 갈 곳·사람·행동 버튼 · 대화·컷신·하루 끝 창 · 속도 · `wander` 봇 · `test_play` | ✅ 2026-12-18 | `1ee5164` |
| G5a | 회색 박스 맵 생성 (`layout.json` → 켤 때 생성) · 장소 영역·위치 인식 · 내비게이션 · 이동 시간 보고 · `test_world` · 맵 보기 화면 | ✅ 2026-12-18 | `1e28750` |
| G5a 결정 | 내비 이동 시간은 `place_link`에 아직 넣지 않음 (TL6 반영은 ②) | ✅ 2026-12-18 | `bc59af6` |
| G5b | 3D 플레이 — 카메라·조작 · 필 위치 ↔ 시뮬레이션(`phil_cross`) · NPC 캡슐 보간 · [E] 상호작용 · 텍스트 UI 겹침 · 3D idle 봇 · `test_play3d` | ✅ 2026-12-18 | `bc59af6` |
| G6a-1 | 저장 — 재실행 기록(SV3) · 자동 저장(SV1·SV5) · 프로필 3칸 · 타이틀 [이어하기] · 데이터가 바뀌면 06:00부터(SV6) · 3D 위치(SV4) · `test_save` | ✅ 2026-12-19 | `b1b3705` |
| G6a-2 | 책갈피 — 저장·불러오기(되감기 `rewound`) · 대화 중 저장(BM9) · 레일 단계 5·6 · 봇 단계 1~6 끝까지 · 06:00 기상 반응(WK1) | ✅ 2026-12-19 | `0f80bea` |
| G6b-1 | 아이템 로직 — 소지품·장착·바닥·보관함(`Items`) · 루프 초기화·persist 금고 · `has()`·`equipped()`·열쇠 실제 값 · 최종 스탯(CB4) · NPC 아이템 행동 · 필 줍기·버리기·사용·장착·보관함 · 재현·BM5 · `test_item` | ✅ 2026-12-19 | `2d1b3a2` |
| G6b-2 | 아이템 화면 — 소지품 창 [I] · 보관함 창(교환 화면 뼈대) · 텍스트 "놓인 것" · 3D 바닥 상자·[E] 줍기·보관함 열기 · 발밑에 버리기 · 말 없는 기상 반응은 창 안 엶 | ✅ 2026-12-19 | `6670f93` |
| G6c-1 | 교환 로직 — 상점(영업·재고·협상) · 거래(사기·팔기·장착품) · 선물 `gifted()` · 훔치기·몰래 넣기(경계 게이지) · 목격자 판정 · 내장 반응(들킴·봄·깨움) · 보관함 주인 앞(BX9)·자물쇠 따기 목격 · 주인 있는 바닥 아이템 = 훔치기(돈가방 털기) · 은신 +3 · 성장 한도(GR1~GR3) · 관계 기본값 · `test_trade` | ✅ 2026-12-19 | `22e2558` |
| G6c-2 | 교환 화면 — 거래·훔치기 모드 · 경계 게이지 · 목격자 🟢🔴 · [협상하기] → 대화 → 다시 열림 · 사람 [💰 거래]·[🕶 훔치기] (3D는 [R] 목록) · 보관함 창·자물쇠 따기에도 목격자 · 내장 반응 bark·성장 힌트를 기록 창에 | ✅ 2026-12-19 | `58fac1a` |
| G6d-1 | 전투·죽음 로직 — 타격(punch·shove) · 맞은 반응(맞섬·도망·웅크림 · 내장 행 call) · 합 단위 실시간 전투(피해·방어·회피·고정 시드) · 기절(필 punched·NPC 쓰러짐)·항복·벗어남 · `fighting()` · 전투 중 제약 · 스스로 죽음·사고 사망 → 그 자리에서 끝 · `test_combat` | ✅ 2026-12-19 | `c2e40e3` |
| G6d-2 | 전투 화면 — 사람 줄 [👊 주먹]·[✋ 밀치기] · 텍스트 전투 창 [공격]·[방어]·[피하기]·[가만히](버튼 한 번 = 한 합 · 시간 멈춤) · 3D [F]·[G]·[Space] · 시계 20% · 15m 벗어나면 도망 · 머리 위 체력 바·맞으면 흔들림 · 스스로 죽음 [⚠ …] → 확인 창 → 그 자리에서 하루 끝 · 맞음 bark | ✅ 2026-12-19 | `5b491bf` |
| G6e-1 | 엿듣기 로직 — 말풍선 시간표(ov 노드 시간·퍼센트 · mo 자기 길이) · 같은 공간이면 들음 → mem·대사 일지 · 비밀은 소곤소곤만 · 그래픽 노블 들어가기(들키기 OH)·나가기(읽은 만큼 시간)·끼어들기 · `test_overhear` | ✅ 2026-12-19 | `a377737` |
| G6e-2 | 엿듣기 화면 — 텍스트 말풍선 기록 "🗨" · 사람 줄 [👂 엿듣기 🟢·🔴] · 그래픽 노블 창(앞부분 흐리게 · [▶ 다음]·[나가기]·[💬 끼어들기]) · 나오면 읽은 만큼 한 번에 · 3D 머리 위 말풍선 | ✅ 2026-12-19 | `fa8e788` |
| G6e-3 | 일지·스탯 — 일지 기록(노드 JN1 · 대사 · 행동 PA8 · 스스로 죽음 SD7) · `game.journal` 저장(세이브 버전 2) · 책갈피 루프 첫 줄(JN15) · 일지 창 [📔 J] · 스탯 창 [📊 K] · 책갈피 이름에 일지 마지막 줄 · 되감기 몽타주에 일지 줄 · `test_journal` | ✅ 2026-12-19 | `47eb2ea` |
| G6f-1 | 하루 끝·엔딩 연출 — 끝 방식별 연출(WK2) → 시계 05:59→06:00 · `passed_out` · 엔딩 아침(`end_radio` → 엔딩 컷신 → 크레디트 → [이어서 놀기]·[처음부터] ED5·ED6) · 타이틀 [엔딩 목록] | ✅ 2026-12-19 | `27e37dd` |
| G6f-2 | 일시정지 메뉴(탭 일지·스탯·소지품·책갈피·설정 · [Esc]·[☰] · I·B·J·K) · 설정(`user://settings.cfg` — 음량 셋·전체 화면·글자 크기·키) · 입력 동작(InputMap) · 키 바꾸기(겹치면 맞바꿈) · 타이틀 [설정] | ✅ 2026-12-19 | `56b64cb` |
| G6f-3 | 3D 원형 메뉴 — [R] = 가까운 대상(사람 > 바닥 아이템 > 보관함)의 행동을 둥글게 · 대표 순위 순 · 시간 멈춤·이동 잠금 · 회색은 이유(locked = 필 혼잣말) · 숫자 키·클릭 · 안내 `[R] +n` · 대상 없으면 목록 창 | ✅ 2026-12-19 | `6b09a15` |
| G6i | 게임 디버그 창 — 3D·텍스트 게임 중 [F12] 별도 OS 창(디버그 빌드만) · 같은 세상의 표·기록·레일 줄 · 봇 조종(idle·ideal·wander·chaos+시드 · 필 입력 잠금 · 대화·컷신 창 0.6초 뒤 봇 선택으로) · 속도 ×100까지 · 단계·시각 바로 이동 · 봇·바로 이동을 쓰면 디버그 세션 = 저장 안 함 · `DebugView`로 debug_sim과 공용 | ✅ 2026-12-19 | `4fbd90e` |
| G6h | 디버그 바로 이동 (RL14-5) — 디버그 화면 "시각 [⏩ 바로 이동]" = 고른 루프·단계·모드로 06:00부터 그 시각까지 실제 규칙대로 (`RailBot.fast_forward`) · 레일 줄에 gate 인물(지금 노드)·막힘까지 남은 분·막힘 건수 | ✅ 2026-12-19 | `9de1715` |
| G6g | chaos 봇 — 시험 목록(RL14-4 형식 inject `kill@`·`end@`·`save@`·`load@`·`absent:`·`release`) · 고정 시드 아무 입력(분마다 다시 정함 → 재현 같음) · 기준표 끝에 결과 · 시험 책갈피 알림이 사라지던 것 고침 | ✅ 2026-12-19 | `f23451c` |
| 고침 1 | 화면 배치 — 상단 줄(시계·루프·상태 배지·버튼)을 정보 칸에서 떼어 화면 전체 폭으로 · 넘치면 둘째 줄로(높이만) · 3D 정보 칸 폭 34%를 400~520px로 고정 · 정보 칸 글자·버튼은 자르지 않고 줄바꿈 · 넘치는 항목 디버그 경고 · [R] 안내·원형 메뉴를 3D가 보이는 영역 가운데로 | ✅ 2026-12-19 | `e1a854b` |
| 고침 2 | 3D 표시 — 원형 메뉴를 대상 둘레에(3D 영역 안으로 밀어 넣음 · 이름은 메뉴 위) · 버튼 불투명 · 같은 자리 사람 간격 0.7→1.2m · 이름표·체력 바·말풍선 높이 엇갈림 · 엿듣기 말풍선 기록 🗨 → 👂 · 3D를 열 때마다 나던 "non-equal opposite anchors" 경고 없앰 | ✅ 2026-12-19 | `acba3b1` |

**다음 할 일**: 모아 둔 고칠 점 한 번에 (3장 G5~G6 "해 보고 나온 것" — 묶음으로 나눠 제안) → ② CSV 구조 확정 … (사용자 결정 2026-12-19: G6를 먼저 끝내고, 해 보며 나온 고칠 점·버그는 그 뒤 한 번에 — 그동안 나온 것은 3장 "해 보고 나온 것"에 모으기만 함)

---

## 1. 원칙

- **원본 = `csv_edited/`** (③ 시트 시스템 뒤 `csv/`로 바꿈 — `tools/convert/convert.py`의 `SOURCE_DIR` 한 곳)
- **`game/data/`는 생성물** — 직접 고치지 않음. 커밋함 (받자마자 게임이 열리고, 변환 결과가 바뀐 곳이 diff로 보임)
- **저장소 하나** — CSV 변경 + 변환 스크립트 + Godot 코드를 한 커밋에. 나중에 나눌 때는 `git subtree split`으로 `game/`을 이력째 떼어 냄 (기준: 다른 사람이 게임 코드만 받아야 할 때 · 그림·음원으로 무거워질 때 · ③이 끝나 구조가 굳었을 때)
- **게임 규칙은 system.md** — 구현 중 규칙이 모자라거나 틀리면 system.md를 고치는 제안을 따로 한다 (여기에 규칙을 새로 쓰지 않음)
- **CSV 구조를 바꾸면 6장에 기록** — ② 구조 확정의 근거
- **GDScript, 모든 변수·함수에 타입** — `debug/gdscript/warnings/untyped_declaration` = 오류 (`any` 금지 규칙). 주석은 한국어, 식별자는 영어
- **단계마다** 제안 → "반영해줘" → 검증 → 커밋 + push (CLAUDE.md 작업 방식)

---

## 2. 폴더 구성

```
gd_project/
├─ csv/ · csv_edited/ · md/ · character/ · map/   기획·데이터 (Godot 프로젝트 밖 → 임포트되지 않음, system 1.4)
├─ tools/convert/convert.py   CSV → game/data JSON (Python 3.9 표준 라이브러리만)
└─ game/                      Godot 4.7.2 프로젝트 (project.godot · Forward+ · 1280×720)
   ├─ data/                   변환 결과 JSON — 직접 수정 금지
   ├─ scripts/
   │  ├─ data/                DataLoader (autoload)
   │  ├─ core/                시간 · 상태(변수·mem) · 조건식 · 루틴 실행기 · 트리거
   │  ├─ dialogue/            대사 실행기
   │  └─ rail/                레일 실행기
   ├─ scenes/                 main.tscn · 디버그 화면 · (나중에) 맵·인물
   │  └─ world/               마을 배치·3D 맵 생성·이동 시간 (G5a — 에디터 도구 없이 켤 때 생성)
   └─ tests/                  화면 없이 돌리는 시험
```

- `.godot/`(캐시)는 `.gitignore`. `*.uid`·`*.import`는 커밋 (Godot 4 권장)
- **실행 방법** (터미널)
  ```
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path game --import   # 처음 한 번·파일 추가 뒤 임포트
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path game            # 화면 없이 메인 장면 실행
  /Applications/Godot.app/Contents/MacOS/Godot --path game                       # 창으로 실행
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path game res://tests/test_data.tscn   # 데이터 시험 (실패 = 종료 코드 1)
  python3 tools/convert/convert.py                                                # 변환 (--check 검사만 · --verbose 경고 모두)
  ```
- macOS에는 `timeout` 명령이 없음 → 화면 없는 실행은 장면이 스스로 `quit()` 하게 만든다

---

## 3. 단계

### G0 준비 ✅ (2026-12-17)
- 한 일: `game/` 프로젝트(`project.godot` · `scenes/main.tscn` · `scripts/main.gd`) · 폴더 뼈대 · `tools/convert/convert.py` 뼈대 · 이 문서 · CLAUDE.md·system 1.1·plan 11장
- 검증: 헤드리스 실행 → "단계 G0: 프로젝트 실행 확인" 출력, 종료 코드 0 · 타입 없는 선언이 오류로 막힘 · 변환 스크립트가 시트 88개를 찾음

### G1 데이터 — 두 묶음
**G1a ✅ (2026-12-18)** 변환 첫판 · D1 · `DataLoader`
- 한 일: `convert.py` 값 변환 + D1 검사 + JSON 출력 · `scripts/data/data_loader.gd` (autoload `Data`) · `tests/test_data.tscn` · 메인 장면에 시트 수·해시 표시
- 검증: 시트 88개 · 행 3,204개 · 오류 0 · 경고 68 (안 쓰는 상수 — 게임 코드가 읽기 시작하면 줄어듦) · 오류를 심은 복사본에서 접두사·int·time·전역 중복·`ref:`·짝 없는 트리거·정의 안 된 `cfg.`를 모두 잡고 출력하지 않음 · Godot 시험 15개 통과(틀린 기대값 → 종료 코드 1 확인)
- CSV는 고치지 않음 — 처음 검사의 오류 29개는 모두 `tpl` 표기(행동 `tpl`·묶음 본문 `{x}`)라 변환기 쪽에서 G1b로 넘김

**G1b ✅ (2026-12-18)** 루틴 처리
- 한 일: 변환기를 모듈로 나눔(`common.py`·`routines.py`·`exprs.py`) · `tpl` 펼치기(TP1~TP9, 결과 보고 `report/tpl.md`) · `label` → 행 번호 · 빈 `next`/`else`/`fail` → 다음 행 번호(마지막 행 = -1) · 루틴 JSON `labels` · 트리거 `row` · `tpl.csv`는 내보내지 않음(TP7) · `Data.label_row()` · 시험 9개 추가
- 검사: D5 전체 · D3 `label` 3줄 · D4 처리 구간(`on_`·`return`·`end`·bark·actor·중복) · D2 첫 줄(괄호 짝 · 모르는 이름 · 없는 id · `mem.` 표기)
- 처음 검사에서 **CSV 오류 14개** → 고침 (아래 표) · 결과: 시트 87개(tpl 제외) · 행 3,252개 · 오류 0 · 경고 152 · Godot 시험 24개 통과 · 오류를 심은 복사본에서 새 검사 모두 감지

| 시트 | 오류 | 고친 것 |
|---|---|---|
| `npc_004` 아서 | 처리 구간 영역에 일반 label `to_party`·`party`·`home` (TR10) | 세 행을 첫 `on_` 위(본 루틴 영역)로 옮김 — 마사·루시의 `to_party`와 같은 자리 · `on_saved` `next` = `to_party` |
| `npc_007` 프랭크 | 처리 구간 영역에 `ar_go`·`ar_lost` (TR10) | `on_ar_go`·`on_ar_lost`로 이름 바꿈 (`call` 구간이 함께 쓰는 몸통 → `return` 때문에 처리 구간에 남김) · `on_stop` `next` = `on_ar_go` |
| `npc_008` 바니 | `ret`·`ret2` `goto` 목적지가 `target` 칸 · 빈 `next`로 `on_` 흘러듦 3곳 · 처리 구간 영역에 `dead` | 목적지를 `next`로 · `on_warm` 소파 뒤 `end` · `on_collapse` `next` = `on_die` · `dead` → `on_dead` (죽은 뒤 다른 트리거가 안 걸리게) |
| `npc_012` 프레드 | 빈 `next`로 `on_open_back`에 흘러듦 | `next` = `on_open_back` |
| `npc_013` 데비 | 처리 구간 영역에 `hide`·`f_alone` | `hide`는 아무도 안 가리켜 label 지움 · `f_alone` 두 행은 본 루틴 영역으로 (혼자 집에 감 · 프레드 조건 `debbie.node == f_alone` 그대로) |
| `npc_015` 낸시 · `npc_018` 마못 | 30:00까지 머문 뒤 빈 `next`로 `on_` 흘러듦 | `end` 행 추가 |

- 예방 (같은 커밋): CLAUDE.md "CSV를 고친 뒤 `convert.py --check` 오류 0" · system 4.12 TR10 아래 "처리 구간에서 이어지는 행을 어디에 둘지" 기준 · 부록 D4 (빈 `fail`만 = 경고 · 처리 구간 범위) · cheatsheet 6장 점검 세 줄

### G2 화면 없는 시뮬레이션 — 세 묶음
- ⭐ 그래픽보다 먼저: CSV 구조 문제는 루틴·조건식·트리거를 실제로 돌릴 때 드러남 → ②를 빨리
- 필 대역 = **가만히 있는 필**(숙소1 · 레일 봇 `idle`과 같음) · 루프 번호·`mem.rail_stage`·필 위치는 디버그 설정

**G2a ✅ (2026-12-18)** 시뮬레이션 핵심 + 디버그 화면
- 한 일: 변환기 조건식 다시 쓰기(`칸_x` 560칸 · 5장) · `scripts/core/` 6개(4장) · `scenes/debug_sim.tscn` · 창 실행 = 메인 → 디버그 화면 · `tests/test_sim.tscn`
- 행동: `move`·`seek`·`follow`·`stay`·`sleep`·`wait_until`·`set`·`lock`·`unlock`·`seal`(DL1 자동 해제)·`end`·`goto`·`branch`·`bark`(기록만)·`show`·`hide` · 필이 대상인 행동은 곁에 없으면 `absent`, 있으면 받아 준 것으로 · `join`은 `end`까지 제자리(G2c) · `return`(G2b) · 아이템·전투·컷신은 0분 성공 + 기록
- 검증: 다시 쓴 조건식 560칸 모두 Godot `Expression` 파싱 · 하루(06:00~30:00) 끝까지 · 실행 오류 0 · 경고 0 · 도착 549번 · 두 번 돌린 기록이 같음(결정성) · 모두 자기 침대에서 하루 끝 · 디버그 화면 한글 표시 확인(창 실행 화면 저장)
- 실패 12개 중 필이 가만히 있어 생기는 것(대화 기다림 시간 초과 · 필 대상 `absent`)은 정상 — 나머지는 아래 "결정 대기"

**G2a 결정 4건 반영 ✅ (2026-12-18 · ⭐ 추천대로)**
| # | 문제 | 반영 |
|---|---|---|
| 1 | `wait_until` 조건을 `param`에 적음 — 토미 `hurt` · 노라 `tire` · 마못 `burrow` | `param` → `cond` (NC1) · cheatsheet 점검 줄 |
| 2 | 도착한 분에 떠나 기다리는 쪽이 못 봄 — 아서 굴 06:50 ↔ 마못 · 마리아 공원 14:09 ↔ 토미 (TR13-2) | 도착한 쪽에 `stay` 1분 · cheatsheet 점검 줄 |
| 3 | 클레어 `set mem.claire_call` (NPC는 `mem` 못 씀 4.18) | 행 지움 → 10:20 bark `bk014_mom` 효과 `mem.claire_call = mem.claire_call \|\| talked(tk014_counsel) && mem.free_play` (듣는 순간 7.4) |
| 4 | 노라 09:00 출발 = 잡화점 여는 분 → `locked` | **규칙**: FA1 목적지 잠김은 **들어갈 때** 판정 (system FA1) · 실행기 `advance_move` |
- 반영하며 함께 고친 것: `follow`·`seek`는 상대가 걷는 중이면 상대의 **목적지**로 감 (마못이 걷는 아서를 출발지에서 기다리던 문제)

**G2b ✅ (2026-12-18)** 트리거
- 한 일: `scripts/core/trigger_runner.gd` — 1분 2·3단계 (조건 평가 → 끊기·처리 구간 이동·보류) · `return`·자동 복귀 이동 · TR11-3/4 · 디버그 화면 구간 칸(⚡트리거·우선순위 · ↩ 복귀 지점 · 보류) · 변환기 `checks.py`(D2·D3 나머지) · 예약어 label 8곳 이름 바꿈 · `tests/test_trigger.tscn`
- 규칙: TR4(jump·call·bark) · TR5(참이 되는 순간 · 보류) · TR6(once·always·cooldown) · TR7(우선순위 · bark 따로) · TR8(끊김 막기 · force · 컷신) · TR9(resume 네 가지 · 남은 시간 · overtime · 자동 복귀 이동) · TR10(깊이 1 · 끼어든 높은 트리거 · 버려진 트리거 되돌림) · TR11(기준 행 · 일반 = 버림 · force = 대기) · 경계(트리거 없이 `on_` 진입 = 우선순위 0)
- 검증: 트리거 시험 14개 (가짜 루틴으로 규칙별 — 우선순위·되돌림 · 끊김 막기·force · bark cooldown · TR11-3 · TR11-4 · 복귀 이동 시간 · jump → 본 루틴 · 이동 중 call → continue) · 규칙을 끈 복사본에서 시험이 실패함 · 실제 하루: 바니 23:00 `collapse` → 23:40 `die`가 끼어듦 → `collapse` 보류 뒤 취소 · 로비 필: 아서·마사 `lobby` call → return → 남은 `stay`
- 단순화 (나중에 맞춤): 이동 중 끊기면 구간의 **가까운 쪽 끝**에서 처리 시작 (TR4-4 길 위 위치 — 오차 ≤ 구간 절반) · 보류 트리거는 노드가 끝난 **다음 분**에 판정 (TR5-2 "노드 종료 시" — 1분 늦음)
- 예약어 label 이름 바꿈 (4.5): 리타 `return`→`evening`(레일 gate `rita:evening` · plan 9장 표) · `follow`→`with_phil` · 네드 `call`→`boss_call` · 클레어 `call`→`mom_call` · 파티 `open`→`opening` · 묶음 `sleep`→`bedtime` · `free`→`free_talk` · 바니 트리거 id `follow`→`follow_phil`

**G2b 결정 4건 반영 ✅ (2026-12-18 · ⭐ 추천대로)**
| # | 문제 | 반영 |
|---|---|---|
| 1 | `stay`에 `anim`도 spot 기본 동작도 없음 93곳 | system 4.14·부록 D3: 오류 → **경고** · `action.csv` `stay` `default_anim` = `idle` · 경고 목록은 G5 그래픽 때 동작 채우기에 씀 |
| 2 | 브루스 `set phil.stealth` (RS2) | 행 지움 → 은신 +`cfg.rob_stealth_gain`은 **필이 돈가방을 훔치는 순간의 효과** (G6 · 그때까지 상수 미사용 경고) · config·stat 메모·plan 8.3 |
| 3 | 브루스 `talk tommy`에 `overhear_id` 없음 | `dlg_011` `ov011_change` 두 줄 추가 · `npc_011` `change`에 연결 |
| 4 | 아서 질식이 끝난 분에 떠남 → 마사·루시 `follow` 실패 | `npc_004` `after_choke` (`stay` 1분 · 새 label이라 `.node`가 바뀜) · cheatsheet 점검 줄 "도착·떠남 모두" |
- `checks.py` `PENDING`은 비움 — 2·3번 검사는 오류로 돌아감

**G2c ✅ (2026-12-18)** 공동 행동 · 필이 대상인 행동 · 하루 검증 (사용자 ⭐ 7건 승인: 한 묶음 커밋 둘 · 필 대역 두 가지 · `interrupt` 0분 · ±1분 · 차이는 보고만 · 토미 `join bruce` · TR12 지금)
- ① 공동 행동 (`f88547a`): `scripts/core/group_runner.gd` — `gather`(필수·선택 · `end`까지 대기 · `absent`/`busy` + `fail_who`) · `join`(기다림 → 주관자를 따름 → `released`면 `next` / `cancelled`면 `fail`) · `release`(대상만·모두 · 열리지 않은 구간은 아무 일 없음) · 늦은 합류(GB4·GB5) · 모이기 실패 → 기다리던 참여자 바로 `cancelled`(GD3) · 참여자가 트리거·강제 시작으로 빠짐(GC1·TR12-3, 필수면 주관자 `absent`) · 주관자 끊김 막기면 참여자 트리거 보류(GC3) · 주관자 `jump` = 취소(GC2) / `call`·복귀 이동 = 일시 정지(TR12-1·2) · call 구간이 본 루틴으로 나가거나 버려지면 취소(TR12-5) · 구간 안 `move`는 함께·잠기면 취소(GC6) · NPC끼리 `talk` = 자동 모이기·해산(GT3·GT4) · 이벤트 `actor`가 참여자로 같은 장소에 있어야 함(ET4-4) · 이벤트 잠금은 `actor` 열쇠·없으면 세계 차원(ET6) · 검사 GT5·GD4 · 토미 `change` → `join bruce`
- ② 필이 대상인 행동: 필 대역 `Sim.setup(…, mode)` = `idle`(가만히) · `follow`(따름) — 디버그 화면 선택 · `escort` = 데려가는 사람과 같은 길(KY2) / 가만히면 `end`에 `refused` · `command` = 필이 스스로 걸어감(필의 열쇠) / 시간 안에 못 오면 `refused` (FA4) · 곁에 없으면 `absent` `fail_who` = phil · `interrupt`는 0분(G3) · `execute`는 G4
- ③ 하루 검증: 도착 기록에 그때 행 `@시트:줄` · 시작한 행 `Sim.visited` → `tools/verify/compare_day.py`가 메모 "HH:MM 도착" 146개와 비교 (보고서 `tools/verify/report/day.md`, 커밋 안 함)
- 검증: 공동 행동 시험 16개(규칙을 끈 복사본에서 실패 확인) · 트리거 14 · 하루 11 · 데이터 24 · 실제 하루: 마못 행사 3명 · 파티 6명 모임·해산 · 결혼식은 데비가 안 오는 기본 하루라 `absent` → 프레드·사무엘 `cancelled`(CSV대로) · 브루스→토미 대화 11:45~11:46
- **하루 비교 (가만히 · 따르는 필 같음)**: 메모 146개 — **맞음 115** · 차이 2 (결정 뒤 맞음 117 · 차이 0) · 갈래 안 탐 26(털린 날·구한 날·약속한 날 등 모두 정상 갈래) · 도착 기록 없음 3(이동 행이 아닌 곳의 메모)
- 단순화: 공동 구간이 열렸는지는 그 분의 지금 상태로 봄(같은 분 늦은 합류 가능 — TR13 분 시작 기록과 1분 차이) · 필 대역은 레일 자동 이동이 없어 `escort`·`command` 자리에 거의 못 감 → 실제 확인은 G4 레일 봇

**G2c 결정 3건 ✅ (2026-12-18, ⭐대로)**: ① `command` 성공 = 필이 마감 안에 시킨 곳으로 **출발**(도착은 기다리지 않음 — system FA4·RL12-4 · `action.csv` `_purpose`) → 리타 08:40 성공 ② 낸시 메모 "인사한 날 06:52 · 안 한 날 06:49" ③ 아서 메모 06:56 · `compare_day.py`는 메모에 갈래별 시각이 여럿이면 가장 가까운 것과 비교 → **실행된 메모 117개 모두 맞음** (차이 0)

### G3 대화
사용자 ⭐ 10건 승인 (2026-12-18): 둘로 나눔(G3a·G3b) · 흐름은 파이썬이 풂 · D10 구조·참조 검사 · 정해진 분 · 효과·기록 시점은 system대로 · `ov` 갈래·효과는 지금(엿듣기 화면은 G6) · 임시 텍스트 화면 둘 · 루프를 넘는 기록은 필 기억에 · 끝나는 기준을 바꿈 · `->back`·소리·표정은 미룸
- **끝나는 기준** (단계 1 흐름은 레일이 있는 G4에서): 대화 413개를 기본 상태에서 선택지 경로 모두 걸어 실행 오류·고리 0 · 낸시 `tk015_work`·리타 `tk003_breakfast` 화면 확인 · (G3b) 하루 시뮬레이션에서 `interrupt`·말 걸기로 시간이 맞게 흐르고 하루 비교 그대로

**G3a ✅ (2026-12-18)** 대사 실행기 · D10 검사 · 대화 보기 화면
- 변환 `tools/convert/dialogues.py`: `ctl` 흐름을 대화 안 상대 번호로 풂 — `go`(이 줄 뒤 · 묶음 범위 규칙을 미리 풂) · `menu`/`cases`(묶음 첫 줄에 선택지·갈래 줄들) · `skip`(고를 것이 없을 때) · `jump`/`fail` · `line`(DT1 셀 줄) · `who`(DE1·DE3 · 선택지 = phil) · `pick`(선택지 이름) / `effect` → `effect_x` [{k: var·mem·stat·rel·door, op, x}] · `locked` → `locked_x` [[식, bark]]
- D10 검사 (오류): 대화 id 모양·번호(ID2·ID3) · 대화 id 없이 시작(DS1) · 모르는 `ctl`·3단계 · 닫을 묶음 없는 `--` · 없는 도착점 · `**` 위 `*` 없음 · 도착점·선택지 이름 중복 · `locked`는 선택지에만(CH3) · 이벤트 첫 줄 `speaker`(DE3) · 거절 bark(PT1 — `npc`·`animal`만, ID5 범위라 라디오 `object`는 뺌) · `voice` 중복 · 새로: `chose()`의 대화·선택지 이름이 있어야 함 · 효과 한 항목 모양 / (경고) 그 외 없는 `?` 묶음(DC9) · 회색만 남을 수 있는 메뉴(CH4 — 회색 조건이 있을 때만, 모두 숨김은 건너뜀이라 정상)
- 게임 `scripts/dialogue/dialogue_runner.gd` (`DialogueRunner`): `step()` → 줄 / 메뉴 / 끝 · `choose(i)` (회색 = 속마음 bark만, CH5) · `run_through()` · `minutes()` (줄 수 ÷ 2 올림 + `time` 칸 · `minutes=`) · `mem`은 듣는 순간 · `effect`는 끝날 때(`->fail`이어도) · `chose`는 고르는 즉시 · `talked`는 끝날 때
- 세계 상태: `chosen_today` · 필 기억 `talked_ever`·`chosen_ever` (첫 루프만 비움) → 평가기 `chose`·`ever_chose`·`ever_talked` / `end.ending` 처음 값 = "" (숫자 0이라 문자열 비교 오류)
- 화면 `scenes/debug_dialogue.tscn`: 대화 찾기·고르기 · 시각 · 상태 칸(`mem.x=TRUE; phil.charm=60; rel(a,b,k)=40`) · 선택지 버튼(회색 🔒) · 끝나면 줄 수·분·효과·일지 · 다음 루프 / 처음부터 · `-- --demo id [N] [--state "…"]`
- 검증: 대사 시험 33개 (규칙별 + 전체 걸어 보기 — 규칙을 끈 복사본 2개에서 실패 확인) · 틀린 CSV 복사본으로 D10 오류 모두 잡힘
- **전체 걸어 보기**: [기본] 대화 413 · 경로 549 · 실행 오류 0 · 막힘 0 / [기억·스탯 최대] 경로 1,143 · 오류 0 · 막힘 0 (`tk014_counsel`만 경로 한도 400에 걸림) · 가장 긴 경로 `tk013_work` 64~67분(데비 조각 수업 `time` 칸)

**G3b ✅ (2026-12-18)** 대화를 시뮬레이션에 연결 (7.6)
- `Sim`: 대화 요청 `request_talk` → **그 분의 노드를 모두 처리한 뒤** 엶 (자동·화면 모드 결과가 같게) · 자동 모드(`talk_auto`, 시험·하루 검증) = `talk_choose`(없으면 고를 수 있는 첫 선택지)로 바로 끝까지 · 화면 모드 = 대화가 열려 있는 동안 `step()`이 시간을 멈춤(PT4) → `finish_talk()` · 대화 기록 `talks`
- 시간: 대화 N분 동안 필과 상대(공동 구간이면 주관자·참여자 모두, 이벤트면 수행자도)가 묶임(`talk_until` — 노드·트리거·강제 시작 정지) · 다른 NPC는 그대로 · `absorb` = 노드 시간에 포함(넘치면 대화가 끝나는 순간 노드 끝) · `pause` = 끝 시각·걸음을 N분 미룸 · 필도 걷던 중이면 미룸
- NPC가 거는 대화: `interrupt`·`command`·`escort`에 `talk_id`가 있으면 대화 먼저(block · 노드 시간 = 대화 시간) → 끝나면 `interrupt` 성공 / `command`·`escort` 시작 · 대화가 `->fail` → 노드 fail(코드 = 대화 실패 코드, PT5) · 필이 다른 대화 중이면 다음 분에 `cond`부터 다시 판정(RL12-6)
- 필이 거는 대화 `player_talk(id)`: 곁에 있어야 · 지금 노드의 `talk_id` · 공동 구간 참여자면 주관자 노드(PT2) · `talk_id`가 없거나 `block`·잠 = 거절 bark `bk{nnn}_busy`(PT1) · `->fail`이면 대화가 끝나는 분에 상대 노드 fail
- NPC끼리 `talk`: `overhear_id`(`ov`)의 갈래를 노드 시작에 정하고(필이 듣지 않는 `quiet` 실행 — 기억은 G6 엿듣기) 효과·`talked`는 노드가 **성공으로 끝날 때** `commit()`(DC1) · 트리거로 끊기거나 실패하면 버림(DC2 · 4.5) — 지금 데이터의 `ov`에는 세상을 바꾸는 효과가 없음(기억만)
- 디버그 화면: 필 곁 NPC마다 "💬 말 걸기" · NPC가 말을 걸면 대화 창(선택지·회색 속마음) → "닫기" = 대화 시간만큼 진행 · `-- --talk-demo`(식당·따르는 필 · 리타가 말을 걸 때까지)
- 검증: 대화 연결 시험 26개(규칙을 끈 복사본 3개에서 실패 확인) · 따르는 필 하루: (결정 전) 08:05 리타 `tk003_dinner` 2분 · 08:40 `tk003_breakfast` 1분 → `command` 08:41 · 하루 비교 그대로 117개 맞음 · 순환 참조(대사 실행기 ↔ `Sim`)는 `close()`에서 끊음
- 단순화: 대화는 그 분 끝에 열림(같은 분 다른 NPC는 대화 전 상태를 봄) · 대화 중 묶인 인물의 트리거는 풀린 뒤 평가(TR5 거짓→참 판정은 그대로)

**G3b 결정 1건 ✅ (2026-12-18, ⭐대로)**: 리타 `npc_003_trg` `dinner_talk` 조건에 `rita.node == dinner` 추가 → 아침 08:05 식당에서 "파티 갈 거예요?"가 더는 나오지 않음 (따르는 필 하루의 대화는 08:40 `tk003_breakfast` 하나)

### G4 레일 + 텍스트 플레이
사용자 ⭐ 12건 승인 (2026-12-18):
1. 둘로 나눔 — **G4a** 레일 실행 로직 · 진짜 필(`player` 모드) · 루프 넘기기 · D11 · 봇 시험 / **G4b** 텍스트 플레이 화면(`play_text.tscn` · 임시 타이틀 · 대화·컷신 창 · 속도 버튼 · `wander` 봇)
2. 끝나는 기준 — `idle` 봇으로 단계 1 하루가 06:00 → 잠 → 30:00, `mem.rail_stage` 2, 막힘 0 / 텍스트 플레이로 단계 1 직접 해 보기(G4b) / 단계 2~6은 봇으로 어디서 멈추는지 보고만
3. 봇 시험은 Godot headless `test_rail`, 파이썬은 정적 검사만 (system RL14·D11 문구 고침) · 봇 `idle`·`ideal`은 G4a, `wander` G4b, `chaos` G6 · `rail_test.csv`는 만들지 않음
4. D11 = 구조·참조·값 모양 오류·경고 · 루틴 시각 대조(RL11 등)는 봇 시험 · 기준표 = 봇 보고서 `tools/verify/report/rail_bot.md`
5. `Sim` 필 모드 `player` — 입력 함수 `phil_*`를 봇과 화면이 함께 씀, 레일이 입력을 거름(turn_back · 숨김 · 집중 모드)
6. 텍스트 플레이 시간: 실제 시간 + 속도 버튼(정지 · ×1 = `sec_per_min` · ×4 · ×20) · 대화·컷신·집중 모드 대기 중 멈춤 · 기다리기·잠은 `fast_forward_mul`
7. 갈 곳 버튼: 바로 붙은 장소만 + 걸리는 분 · 레일 밖도 숨기지 않고 누르면 `turn_back` · 자동 이동 중 잠금
8. `game_state.gd`: 루프를 넘는 것 = `mem` · `ever_*` · `ends` · `loop` · 필 스탯 · LE6 순서(end 값 → 엔딩 판정·기록만(연출 G6) → `phil_wake`) · 저장은 G6
9. 텍스트 컷신 창(그림 id는 글자로) — `van_leave`·`van_return`, `opening`은 새 게임에서 한 번 · D12 구조 검사
10. `execute`는 틀만 (조작 잠금 + effect)
11. 레일 `label`은 예약어 검사 없이 같은 레일 안 중복만 오류
12. 게임 바깥 화면 결정 → 8장 (만드는 것은 G5~G6, G4b 임시 타이틀은 "새 게임 · 끝내기"만)

**G4a ✅ (2026-12-18)** 레일 실행기 · 플레이어 필 · 루프 넘기기 · D11·D12 · 봇 시험
- 변환 `tools/convert/rails.py`: D11(RL1·RL2 · 장소·인물·bark·행동 id · `only` 값 · `late`·`late_act`·`hurry` · `gate` 구간은 `none`·`hurry`만 · `auto`면 `route_to`·`late none` · 대화 목표 막힘 · `talked(mo…)` 금지 · `wait_until`이면 `seat_` · RL10 · 레일 안 label 중복 · `gate` label이 있는지·단계 조건) · 레일 전체에 `effect`가 없으면 경고 · 보고서 `tools/convert/report/rail.md` / D12(첫 줄 `speaker` · `*` 금지 · `?` 닫힘 · 그림 `{cut}_nn` · 쓰는 곳) / `effect` → `effect_x`(rail·player_action) · `phil_wake` → `phil_wake_x`
- 게임 `scripts/core/rail_runner.gd` (`RailRunner`): 켜기(RL1) → `cancel` → `goal`·`from`이면 넘김(RL2 · `effect_x`) → 자동 이동(RL4-1 · `route_to` 인물이면 곁에서 `goal`의 대화를 시작) · 늦음(`hurry`·`execute`, RL5) · 막힘(RL13, 출시판 `skip_stuck`) · 혼잣말(RL7, 구간마다 한 번) · 집중 모드(FO — 허용 행동을 할 때까지 시간 정지, NPC 난입·`command`·`escort`는 풀린 뒤로) · 입력 거르기(`allowed_places`·`path_ok`·`wait_limit`·`sleep_mode`·`can_wake`·`talk_ok`·`act_ok`)
- `Sim` `player` 모드: `phil_go`(밖이면 `turn_back` + `bk001_turn_back`) · `phil_walk` · `phil_wait` · `phil_sleep`·`phil_wake_up` · `phil_act`·`phil_execute`(효과 · `acted()` · `witness` always면 `saw()`) · `phil_talk` · `phil_options()` · 컷신 `play_cut`·`finish_cut`(차 봉인·해제 → `{차}_leave`·`_return`) · 시간이 5걸음 넘게 멈추면 오류
- 효과 `scripts/core/effects.gd` (`Effects`): 대사·레일·행동이 함께 씀 · `인물.place = 장소` 효과 = 순간 이동
- 루프 `scripts/core/game_state.gd` (`GameState`): `start_day` → `finish_day`(slept / stayed_up · end 값 · 엔딩 판정 기록 · `phil_wake_x` reset·+·-·`~` · `mem`·`ever` 넘김 · `ends` · `history`)
- 봇 `scripts/core/rail_bot.gd` (`RailBot`): `idle`(집중 모드 허용 버튼만) · `ideal`(목표로 바로 · 레일 안에서만 걸음) · 책갈피 저장·불러오기는 G6a-2부터
- 디버그 화면: 필 모드 "레일 + idle 봇"·"레일 + ideal 봇" · 레일 한 줄(구간·마감·집중 모드·안내) · 필 행 · 컷신은 기록만 · `-- --rail-demo`
- 검증: 레일 시험 41개(가짜 레일로 규칙별 + 봇 + 루프 넘기기 · 규칙을 끈 복사본 4개에서 실패 확인) · 다른 시험·하루 비교(117 맞음 · 차이 0) 그대로 · 결정성(같은 하루 두 번 같은 기록)
- **봇 결과**: 단계 1 17구간(컷신 `van_leave` 12:30·`van_return` 18:00 · 29:01 hurry → 잠) · 2 16구간 · 3 19구간(체포 → 유치장) · 4 12구간 — `idle`·`ideal` 모두 끝까지 · 막힘 0 · 단계 1→5 / 단계 5 `save`·6 `again`은 책갈피 집중 모드에서 멈춤(G6)
- 판단: 집중 모드는 필이 걸음을 마친 뒤 시작(이동 중 `goal`이 먼저 참이면 교착) · 길 위에서 트리거로 멈춘 사람은 그 길과 끝 장소 둘 다에서 곁(`road`, TR4-4 — 같이 걷던 필과 엇갈려 `absent`가 나던 것) · `acted()`·`saw()`는 `witness` = always만 (은신 판정은 G6)

**G4a 결정 4건 ✅ (2026-12-18, ⭐대로)** — system 반영: ① 레일 단계(`mem.rail_stage`)는 06:00에만 켜짐(RL1) ② 그날 끝났거나 풀린 레일은 그날 다시 안 켜짐(RL1) ③ `hurry`로 잠 구간에 도착하면 바로 잠(RL5) ④ `turn_back` 혼잣말 `bk001_turn_back` 추가(`dlg_001` · `player_action.csv` `bark`, RL4)
**G4b ✅ (2026-12-18)** 텍스트 플레이 화면 (⭐11건 승인)
- 장면: 메인 장면 = 임시 타이틀 `scenes/title.tscn`(새 게임 · 끝내기 · 아래 작은 글씨로 단계·시트 수·해시 — G1a 메인 장면을 옮기고 `main.*`는 지움) → `scenes/play_text.tscn`
- `scripts/ui/play_text.gd` (`PlayText`): 위 줄(시각·루프·⏸ ×1 ×4 ×20) · 🎯 집중 모드 띠 · 📍 장소·곁의 사람 · 필 상태(걷는 중 %·기다림·잠) · 💭 안내 · 갈 곳(바로 붙은 장소 + 분, 레일 밖도 보이고 누르면 돌아섬) · 사람(💬) · 행동(기다리기·잠·상호작용) · 기록 창(혼잣말·도착·대화 요약) · 덮는 창(대화·컷신·하루 끝 → [다음 날])
  - 시간: `sec_per_min`초에 1분 ÷ 속도 · 기다리기·잠은 `fast_forward_mul`배 · 덮는 창·집중 모드 대기 중 멈춤 · 한 프레임 최대 400분
  - 버튼은 `press_*()` → `Sim` 필 입력 함수만 부름 (화면은 규칙을 새로 만들지 않음) · 거절 이유는 회색 글씨 · 집중 모드 허용 버튼은 🎯 강조(나머지도 보이고 누르면 거절)
  - 새 게임 = 컷신 `opening` → 루프 1 · 하루 시작 때 레일 켜기만 미리(`rail.start_now()` — 06:00 첫 화면에 레일 상태가 보이게)
  - 실행 인자(화면 확인용): `-- --skip-opening` · `--stage N` · `--to HH:MM`(창은 첫 버튼으로 넘김) · `--stop-at-talk`
- `scripts/ui/talk_panel.gd` (`TalkPanel`): 대화·컷신 공용 창 — 디버그 화면도 이것을 씀 · 컷신은 [다음]으로 한 줄씩, 그림 id는 `[그림 opening_01]` 글자 · `scripts/ui/play_names.gd` (`PlayNames`): 장소·인물·대상 이름(비면 id)
- 행동 버튼 `Sim.phil_actions()`: `player_action` interact 중 `cond` 참 · 대상이 곁에(인물 = 곁의 사람 · 장소 = 바로 붙은 장소(문 앞) · 아이템 = 이 장소 `item_init` · 보관함 = 이 장소 `container`) · 회색 `locked_x`(🔒, 누르면 혼잣말 — 변환기가 `player_action` `locked`도 `locked_x`로) · 레일이 숨기는 것(RL6 자물쇠 따기·스스로 죽음 `rail.act_hidden`) · 죽음(`ends_loop`)은 G6까지 숨김 · 잠은 잠 버튼 · 타격(strike)은 G6
- `wander` 봇 (`RailBot`): 10분마다 레일 밖 이웃 장소로 가 봄 → `test_rail`에서 단계 1~4 끝까지 (turn_back 15·15·65·9번)
- 검증: 플레이 화면 시험 16개 — **화면 버튼으로 단계 1 하루 끝까지 = idle 봇 하루와 기록 160줄 같음** · opening·중계차 컷신 창 · 하루 끝 → 루프 2 stage2 · 속도·정지·빨리 감기 · 돌아서기 · 행동 버튼(장소 조건·회색·숨김) / 규칙을 끈 복사본 2개에서 실패 확인 · 레일 시험 45개 · 다른 시험·하루 비교 그대로 · 화면 찍어 확인(타이틀 · 06:00 · opening · 대화 · 09:03 집중 모드 · 하루 끝 · 디버그 대화 창)

**G4b 결정 대기 ⭐**
| # | 내용 | ⭐ 추천 |
|---|---|---|
| 1 | ✅ (2026-12-18 ⭐대로) `player_action` `compliment`(칭찬하기)의 `cond`가 비어 라디오도 대상이 됨 | `cond` = `target != radio` (CSV 한 칸) |

**G4b 해 보고 나온 것** (사용자가 텍스트 플레이로 해 본 뒤 여기에 모음 → G5 전에 반영)
- (아직 없음)

### G5 회색 박스 맵
사용자 ⭐ 12건 승인 (2026-12-18):
1. 둘로 나눔 — **G5a** 맵 생성·이동 시간 (끝 = 생성 검사 오류 0 + 이동 시간 보고서) / **G5b** 3D 플레이 (끝 = 사용자가 3D로 단계 1 + 3D idle 봇 단계 1 끝까지·막힘 0)
2. 게임을 켤 때 `layout.json`에서 바로 생성 — 에디터 도구·장면 파일 없음 (`convert.py`가 `map/layout.json` → `game/data/_layout.json` 복사, 데이터 해시에 넣음)
3. 생김새: 바닥 판(장소 종류별 색) · 벽 3 m · 지붕 없음 · 문 = 구멍 + 얇은 문짝 (열린 통로 = 구멍만) · spot = 기둥 + 이름 · 장소 이름 = 바닥 글자 · 차 = 제자리 상자 · 모두 1층
4. 장소 영역 `Area3D` · 필 = 가장 작은 영역 · 길 위 = 가장 가까운 야외 장소 (W6)
5. 이동 시간 = 내비게이션 경로 ÷ (`walk_speed` × `sec_per_min`) 올림 → `map/travel_auto.csv` · G5a는 `build_map.py` 값(= `place_link` `auto`)과 차이 보고만, `place_link` 반영은 따로 결정
6. `test_world`: 영역·문·spot 수 · spot이 자기 영역 안 · `place_link`마다 경로 · 잠긴 문 막힘
7. (G5b) 카메라: 약 55° 비스듬히 따라가는 3인칭 · 휠 확대
8. (G5b) 조작: WASD 4 m/s · 잠긴 문은 충돌로 막음
9. (G5b) 필 위치 ↔ 시뮬레이션: 3D에서 장소가 바뀌면 도착 기록 · 레일 밖 영역은 문턱에서 막고 돌아서기 혼잣말 · 자동 이동·`hurry`는 내비게이션이 걷게 하고 조작 잠금 · 집중 모드는 이동 키 잠금 · 3D에서는 `phil_go`를 쓰지 않음
10. (G5b) NPC: 캡슐 + 이름표 · 머묾 = 노드 spot(없으면 `entry`) · 걷기 = 경로 위 진행률로 보간 · 1분 처리 결과만 따름
11. (G5b) 상호작용 `[E]`: 짧게 = 대표 행동 · 길게 = 목록 창 (원형 메뉴 G6) · 기다리기는 `seat_` 근처, 잠은 침대 근처
12. (G5b) PlayText UI를 3D 위에 겹침 · 타이틀 [새 게임 (3D)]·[새 게임 (텍스트)] · 3D 필 + idle 봇 단계 1 headless (도착 시각 차이는 보고만)

**G5a ✅ (2026-12-18)** 맵 생성·이동 시간
- 변환: `convert.py`가 `map/layout.json`을 `game/data/_layout.json`으로 복사 (`_manifest.json` `layout` · 해시에 넣음) · `Data.layout`
- `scripts/world/town_layout.gd` (`TownLayout`): 배치 + `place.csv` → 장소 사각형·길·문(선분·바깥 방향·너머 장소)·spot · 울타리 야외(W3a — 입구를 그린 야외, `_front` 제외) · 문 앞 spot `door_…` 계산(SP17 — 자기 쪽 `door_{이름|너머}`, 너머 쪽 `door_{자기}`, 문에서 0.6 m) · `place_at`(RM10: 실내 가장 작은 것 → 야외 가장 작은 것 → 길이면 0.5 m 격자 BFS로 가장 가까운 야외 장소, 울타리는 입구로만 — `build_map.py` `outdoor_owner`와 같은 방식) · 거리 기준점 `ref_point`(W7) · `link_opening`(TL7)
- `scripts/world/town.gd` (`Town`): `build(layout)` — 길·장소 바닥(깊이마다 1 cm씩 올려 겹침 깜빡임 방지) · 장소 노드 `Places/{id}/`(`Area` · `Spots` · `ItemSpots`(`i_`) · `DoorSpots` · 바닥 이름) · 벽 = 실내 장소 네 변에서 **같은 선 위 모든 문 구간을 뺀** 상자(문은 자식 면에 그려지므로 parent 쪽 벽도 뚫림) · 울타리 1.2 m · 차 벽 1.8 m · 문짝 = 잠금이면 충돌 켬(`set_locked`, 장소 단위 system 3.1 — 처음 값 `lock_init`) · 내비게이션 메쉬를 켤 때 구움(바닥 판 y = 0 + 벽 상자 · 문짝은 넣지 않음 = 모두 열린 것 · 칸 0.1 m · 반지름 0.3 m) · `nav_path`·`nav_distance`·`spot_3d`
- `scripts/world/travel_measure.gd` (`TravelMeasure`): `place_link` 행마다 기준점 ↔ 기준점 경로 → 분 → `map/travel_auto.csv`(`from,to,auto,opening,meters` — Godot만 씀) · 보고서 `tools/verify/report/travel.md`
- 맵 보기 `scenes/debug_map.tscn` (WASD·휠·Q/E · N = 내비 메쉬 · 마우스 아래 장소 · `-- --look x,z,거리,각도 --nav`)
- `project.godot`: 내비 칸 0.1 m · `map_use_async_iterations` 끔 (켜 두면 첫 갱신이 비어 경로가 안 나옴)
- 검증: 맵 시험 24개 — 장소 78 · 영역 = 배치 사각형 · 문짝 55 · 열린 통로 1 · spot Marker3D 233 = 배치 · `spot.csv`·`entry`·`i_entry` 빠짐 0 (D6 SP15) · spot 233개 자기 장소 안 · 문 앞 spot 114개 겹침 0 · 길 위 15714칸 모두 장소 · 울타리(park) · 연결 96행 모두 경로 · 잠긴 문 막힘·연 문 지나감·열린 통로·벽 / 규칙을 끈 복사본 4개(문 구멍·처음 잠금·울타리 칸·울타리 벽)에서 실패 확인 · 다른 시험 8종·하루 비교(117) 그대로 · 화면 찍어 확인(전체 · 숙소 · 내비 메쉬 · spot 기둥)
- **이동 시간 결과**: 연결 96 — 같음 85 · 다름 11 (모두 ±1분 — 내비 경로는 격자보다 곧고, 반지름 0.3 m만큼 모서리를 돌아 조금 길어지기도 함) · 경로 없음 0 · 열린 통로 다름 0. 맵 생성 약 0.2초

| 연결 | `auto` → 내비 |
|---|---|
| `house_ned_bath` ↔ `house_ned` | 3 → 2 |
| `house_claire_bedroom` ↔ `house_claire` | 2 → 1 |
| `church_rectory` ↔ `church` | 2 → 3 |
| `church_tower` ↔ `church` | 4 → 3 |
| `house_ned_front` ↔ `park` | 6 → 7 |
| `house_claire_front` ↔ `hospital_front` | 5 → 4 |
| `restaurant_front` ↔ `church_front` | 6 → 5 |
| `hospital_front` ↔ `house_fred_front` | 3 → 2 |
| `bar_front` ↔ `house_claire_front` | 3 → 2 |
| `park` ↔ `cliff` | 8 → 7 |
| `cliff` ↔ `house_fred_front` | 6 → 5 |

**G5a 결정 대기 ⭐**
| # | 내용 | ⭐ 추천 |
|---|---|---|
| 1 | ✅ (2026-12-18 ⭐대로 — 넣지 않음) 내비 이동 시간 11곳을 `place_link` `auto`에 넣을까 — 임시로 넣어 보니 레일·플레이 시험은 그대로, 하루 비교는 117 → 114 (클레어 `npc_014` 08:48·08:50·17:25 도착이 2분 빨라짐) | **지금은 넣지 않음** — `travel_auto.csv`만 두고, 파이썬이 읽어 `auto`를 갱신·`fixed` 우선·변경 보고하는 단계(TL6)는 ② CSV 구조 확정 때 · G5b NPC 걷기는 `place_link` 분에 맞춰 보간하므로 3D에서도 어긋나지 않음 |

**G5b ✅ (2026-12-18)** 3D 플레이 (⭐7~12)
- 장면 `scenes/play_3d.tscn` · `scripts/ui/play_3d.gd` (`Play3D`) — `Town`을 만들고 `PlayText`(3D 모드)를 `CanvasLayer`로 겹침 · 타이틀 [새 게임 (3D)]·[새 게임 (텍스트)]
- 필: `CharacterBody3D` 캡슐(반지름 0.3 m) · WASD·화살표 4 m/s · 벽·잠긴 문짝 충돌(벽을 따라 미끄러짐) · 카메라 55° 따라가기 · 휠 5~45 m
  - 이동 키 잠금: 창(대화·컷신·하루 끝) · `phil_block` · 시뮬레이션이 걷게 함 · `rail.move_block`(자동 이동 구간·집중 모드) · 기다리기·잠 — 기다리는 중 이동 키 = `phil_stop_wait`
  - 경계: 매 걸음 서 있는 곳의 장소(`place_at`, RM10)가 시뮬레이션 필 장소와 다르면 `Sim.phil_cross(장소)` → 도착 기록·`rail.on_phil_stop` / 레일 밖이면 `turn_back` + `bk001_turn_back`, 문턱 안쪽으로 되돌림 (혼잣말은 1.5초에 한 번) / 걸을 곳 밖(맵 가장자리)도 되돌림
  - 시뮬레이션이 걷게 하면(자동 이동·`hurry`·escort) 지금 위치 → 도착 장소 `entry`의 내비 경로 위 진행률로 보간 · 순간 이동(체포 등)·새 하루는 `entry`(자는 중이면 침대) · 기다리기·잠은 가장 가까운 `seat_`·`bed_`로 다가감
  - 문 잠금 동기화: 장소 문 상태 `locked`(필에게 열쇠 없음)·`sealed`이면 문짝 충돌 · 필이 그 장소 안이면 열림(안에서는 나갈 수 있음)
- NPC: 캡슐 + 이름표 · 머묾 = 지금 행의 `spot`(`{self.bed}` = 침대, 없으면 `entry`) · 같은 자리 겹침은 0.7 m씩 비켜 섬 · 걷기 = 구간마다 지금 위치 → 도착 장소 `entry` 내비 경로 위 진행률(`minute_frac`로 분 사이도 부드럽게) · `shown` 거짓이면 숨김
- [E] = 대표 행동(집중 모드 허용 행동 → 3 m 안 곁의 사람 말 걸기 → 의자 2 m 안 기다리기 → 침대 2 m 안 잠 → 문 앞 장소 행동 · 없으면 아무것도 안 함) · [R] = 사람·행동 목록 창 열기/닫기(떠 있는 동안 시간 멈춤·이동 잠금, 목록에서 행동하면 닫힘) · 화면 아래 안내 줄 · `--list`
- `PlayText` 3D 모드: 왼쪽 34% 반투명 패널 · 갈 곳 버튼 없음 · 사람·행동은 목록 창에서만 · 기다리기·잠 버튼은 의자·침대 근처에서만(집중 모드 허용이면 어디서나) · `minute_frac()`
- `Sim.phil_cross` · `phil_stop_wait` (3D 입력 — 레일 거르기는 `phil_go`와 같음)
- 검증: 3D 플레이 시험 17개 — **3D + idle 봇 단계 1 끝까지**(집중 모드는 [E] 대표 행동 · slept · 단계 1→2 · 막힘 0 · 오류 0 · 자동 이동 106분 보간 중 필 자리 = 시뮬레이션 장소 · NPC 머무는 자리 모두 그 장소 안) · 보고: 필 도착 3D 44 = 텍스트 봇 44, 다른 줄 0 / 직접 걷기(숙소1 → 복도 도착 기록 · 잠긴 방 2 막힘 · 레일 밖 로비 문턱 되돌림 + 혼잣말 · 집중 모드 잠금 · 라디오 곁 [E] = 말 걸기 · 의자 근처 [E] = 기다리기 · 기다리다 이동 키 → 멈춤 · 의자에서 멀면 기다리기 버튼 꺼짐 · 자동 이동 보간 · 순간 이동) / 규칙을 끈 복사본 3개(레일 거르기·집중 모드 잠금·문 잠금 동기화)에서 실패 확인 · 다른 시험 9종·하루 비교(117) 그대로 · 화면 찍어 확인(06:00 숙소1 · 09:03 집중 모드 안내 · 광장 목록 창 · 대화 창 · 중계차 앞)
- 참고: 광장 목록의 "필"은 주인공이 아니라 마못(`character.csv` 이름 = 필) — 이름이 같아 헷갈리면 G6 이름표 정할 때

**G5b 해 보고 나온 것** (사용자가 3D·텍스트로 해 본 뒤 여기에 모음 → G6 전에 반영)
- ✅ (2026-12-18) 자동 이동 때 필이 1분쯤 서 있다가 1분어치 점프한 뒤 걸음 — `Sim.step`이 처리 끝에 `now`를 1 올리는데 보간이 `now`를 그대로 써서, 걷기 시작 분에 이미 1분 진행한 것으로 계산함 (NPC도 같음). 화면 시각 = `now − 1` + 분 안 진행률로 고침 · 시험 2개 더함(첫 분 출발점 그대로 · 분 중간이 그 분 처음과 끝의 가운데)
- ✅ (2026-12-18) [E]를 길게 눌러 목록 창을 띄우면 시간이 멈춰야 함 — 목록이 떠 있는 동안 시간 멈춤(`PlayText.paused()`) · 분 안 진행률도 그대로(3D 위치가 튀지 않음) · 이동 키 잠금(멈춘 시간에 걸어 다니지 못하게) · 목록에서 행동을 하면 닫히고 다시 흐름 · 시계 옆 "⏸ 목록 — 시간 멈춤" · 함께 고침: ⏸·속도를 바꿔도 분 안 진행률 유지(전에는 0으로 돌아가 3D 위치가 뒤로 튐) · 시험 3개 더함
- ✅ (2026-12-18) E를 짧게 눌러도 목록이 떠 시간이 멈춤 — 대표 행동이 없으면 목록을 여는 예비 동작 때문. **[E] = 대표 행동만 · [R] = 목록**으로 나눔 (길게 누르기 없앰 · ⭐10 고침) · 시험 1개 더함
- ✅ (2026-12-18) 대화가 끝나도 대화 시간만큼 시간이 가지 않음 — 시뮬레이션은 필·상대를 대화 분만큼 묶어 두지만 화면은 그 분을 평소 속도로 흘렸음 (system 7.6 "마치면 그만큼 한 번에 경과"와 다름). 창을 닫으면 필이 풀리는 분까지 1분 처리를 그 자리에서 돌림(`PlayText.skip_blocked_time` — 텍스트·3D 공용, 처리 횟수·순서는 그대로라 하루 기록 같음) · test_play 시험 1개 더함
- ✅ (2026-12-18) 단계 1 중계차 출발(12:30) 컷신이 끝나도 시간이 가지 않음 — 봉인된 차 안 330분(12:30 → 18:00)을 평소 속도로 흘림(×1에서 실제 8.2분 · 빨리 감기도 아님). 필이 봉인된 장소(떠난 차, VH3) 안이면 봉인이 풀리거나 다음 창이 뜰 때까지 한 번에 경과 → 출발 컷신을 닫자마자 18:00 복귀 컷신 (`skip_blocked_time`·`phil_sealed` · 컷신 없이 봉인된 곳에 있게 돼도 `_process`가 넘김) · test_play 시험 1개 더함
- ✅ (2026-12-18) 잠은 시간을 골라 한 번에 넘기고 싶음 (전에는 ×20 빨리 감기 · 버튼은 "아침까지"·"1시간" 둘) → **system TS3·SL3·SL4·SL5·RL6·FO6 바꿈** (plan 변경 기록 같은 날): [잠자기…] → 깰 시각 창(`overlay = "sleep"` · 시간 정지 · 30분 단위·최대 12시간 · 24시 넘는 시각은 05:30처럼 · 마감 칸 묶음 · [취소]) → 고른 시각까지 한 번에(`skip_blocked_time`) · **[일어나기] 없앰** (`phil_wake_up`은 시각·안전장치·깨우는 사건만) · 레일 집중 모드 잠·`auto`는 가장 긴 칸 하나 (`RailRunner.sleep_choices` · `Sim.phil_sleep_choices` · `phil_sleep(until)` = 고른 깰 시각, 목록에 없으면 거절) · **고른 시각 = 깨어 있는 첫 분**: Sim은 분 처리 맨 앞(레일 확인 전)에서 깨움 → 레일이 같은 분에 goal을 봄 · 화면은 그 분 처리 전에 같은 깨우기를 해서 시계가 고른 시각에 멈춤 (전에는 `_tick_phil`에서 깨워 레일이 1분 늦게 넘어감) · 구간 goal을 막 이룬 틈(깬 직후 다음 분 전)에는 잠 칸 없음 — 단계 4 잠 1에서 깬 직후 10시간을 다시 고르지 않게 · 창은 4열 격자(최대 25칸이 한 화면에) · 확인용 인자 `--sleep` · 3D 침대 근처 [E] → 같은 창 · 기다리기는 빨리 감기 그대로 · 시험: test_rail +2 · test_play +7(단계 4 잠 튜토리얼 화면 포함) · test_play3d +1

### G6 게임 시스템 — 일곱 묶음 (2026-12-19 사용자 ⭐ 승인 "추천대로 G6a 진행해줘")

| 묶음 | 내용 | 규칙 |
|---|---|---|
| G6a | 저장·책갈피 (둘로: G6a-1 재실행 기록·자동 저장·프로필·이어하기 → G6a-2 책갈피·되감기·레일 단계 5·6) | 6.4 SV·BM |
| G6b | 아이템 기초 — 소지품·돈·놓인 아이템·열쇠·장착·보관함·소지품 화면 | 5.4 PI·IN·IA·BX·MO · EQ |
| G6c | 교환 — 상점·거래·선물·훔치기 · 목격자 판정 · 돈가방 털기 → 은신 | 5.4 XC·SH·TD·ST · 5.5 |
| G6d | 전투·죽음 — 타격 · `fighting()` · 기절 · 죽음·스스로 죽음 | 5.2 · 6.1 SD |
| G6e | 엿듣기 그래픽 노블 · 일지 · 스탯 화면 | 7.2 · 4.13 · 4.17 |
| G6f | 화면 정리 — 원형 메뉴 · 일시정지 메뉴 탭 · 설정 · 하루 끝 연출 · 엔딩 연출·목록 | 5.1 · 8장 · LE2·WK2 · ED5 |
| G6g | chaos 봇 · 레일 봇 전체 시험 | RL14 |

**G6a 정할 점** — 사용자 ⭐ 11건 승인 (2026-12-19)
1. 범위: 자동 저장(SV) · 프로필 3칸 · 책갈피(BM) · 타이틀 [이어하기]·[새 게임]·프로필 (설정·엔딩 목록은 G6f)
2. 재실행 기록 = Sim의 필 입력 함수 호출 `분 처리 횟수, 함수, 인자` + 대화 선택 번호 → 06:00부터 화면 없이 다시 넣음
3. 재현 검사: 세상 요약(`Sim.digest`)을 저장 때 값과 비교 · 시험 "중간 저장 → 이어하기 → 끝까지 = 한 번에 한 하루"
4. 3D 위치·방향을 함께 저장 (SV4)
5. 되감기 연출(BM6)은 그림 없이 간단히 — 몽타주 장면은 G6e
6. 책갈피 창: 임시로 [B] 키·버튼 (일시정지 메뉴는 G6f) · 해금 전 회색 · 집중 모드면 강조
7. 책갈피 이름 = 루프·시각·장소·대화 상대 (일지 마지막 줄은 G6e)
8. 대화 중 저장(BM9)을 지금 함
9. 파일 `user://save_{n}.json` · `version` · 데이터 해시 (SV6·SV7·BM13)
10. 레일 봇이 책갈피 저장·불러오기 → 단계 1~6 끝까지 + 단계 7 자유
11. 둘로 나눔 (G6a-1 → G6a-2)

**G6a-1 기록** (2026-12-19)
- 재실행 기록 (`Sim`): `step()`이 `_step_body()`를 감싸 **분 처리 횟수 `step_count`**를 셈 — 시간이 가지 않은 처리(집중 모드 대기 FO3)도 셈, 대화·컷신으로 멈춘 호출은 안 셈. 화면이 넣은 입력만 `replay_log`에 `{s, f, a}`로 남김: `go`·`stop_wait`·`cross`(3D)·`wait`·`sleep`·`wake`(잠 미리 깨움 `phil_wake_due`)·`act`·`talk`·`talk_done`(고른 선택지 번호 — `DialogueRunner.path`)·`cut`·`cut_done`. 분 처리 안(봇·레일 안전장치·자동 대화)에서 부른 것은 남기지 않음 → 재현 때 저절로 다시 일어남
- 재현 `Sim.replay(log, steps)`: 입력마다 그 횟수까지 분 처리 → 입력 → 마지막 저장 횟수까지 · 대화는 기록된 번호로 끝까지 돌리고 닫음(화면이 닫는 자리와 같음) · 컷신은 흐름만 돌리고 닫음 · 대화가 열린 채 막히면 "재현 막힘"
- 세상 요약 `Sim.digest()`: 분·횟수·모든 인물(장소·행동·행·이동·바쁨·대화·잠)·변수·`mem`·문·스탯·레일 구간의 md5 → 다르면 개발판 오류 + 화면 ⚠
- 저장 파일 `SaveStore` (`scripts/core/save_store.gd`): `user://save_{n}.json` = `version`·`data_hash`·`saved_unix`·`mode` + `game`(① `GameState.to_dict`) · `day`(② `{steps, log, digest, now}`, 하루 끝이면 없음) · `phil3d` · `bookmarks`(G6a-2) — 값 사전은 `JSON.from_native`(정수·실수 그대로)
- 자동 저장 (`PlayText.save_now`): 06:00(새 게임·다음 날 · 컷신 중이면 닫은 뒤) · `save_interval_minutes`(30분)마다 · 하루 끝 화면(다음 루프 06:00부터) · 게임 종료(`_exit_tree`) — 대화·컷신·상황 행동 중이면 끝난 뒤로 미룸(SV5). **판단**: 종료만은 대화 중이어도 저장 → 불러오면 그 대화가 처음부터 다시 열림 (기록은 대화를 연 분 처리까지라 세상은 같음)
- 이어하기 (`PlayText.load_game`): ① 받기 → 06:00 → 재현 → 요약 비교 · 데이터 해시가 다르면 ②를 버리고 그 루프 06:00부터 + 없어진 기억 변수 버림(SV6) + 지금 해시로 다시 저장
- 3D: 저장 때 몸체 위치·방향 → 이어하기 때 같은 장소면 그 자리에 세움 (`Play3D._ready`)
- 타이틀 (`title.gd` STAGE "G6a"): [이어하기](가장 최근 프로필 · 그 모드) · [새 게임 · 프로필] → 3칸 (비어 있음: 3D로·텍스트로 시작 / 차 있음: 이어하기·새로 시작·지우기 — 확인 창 한 번) · 확인용 `--profiles`
- 프로필이 정해지지 않은 화면(시험·`--to` 화면 확인)은 저장하지 않음 (`SaveStore.profile = -1`)
- 시험 `test_save` 9개: ① 왕복 · 자동 저장 간격 · 12:00 저장 → 이어하기(입력 10개 · 요약 같음) → 하루 끝까지 = 한 번에 한 하루(163줄) · 하루 끝 저장 → 루프 2 06:00 · 데이터 바뀜 · 요약 어긋남 알림 · 3D 위치·방향 — 기록을 끈 복사본에서 4개 실패

**G6a-2 기록** (2026-12-19)
- 책갈피 한 칸 (`scripts/core/bookmarks.gd` `Bookmarks.make`) = 그날의 바탕 ①(`game0`) + 그 순간까지의 재실행 기록·횟수·요약 + 이름 재료(루프·시각·장소·대화 상대·고른 경로) + `data_hash` — 재실행 기록과 같은 방식이라 세상 전체를 담지 않음
- 이름 `Bookmarks.label` = "루프 N · 시각 · 장소 · ○○와 대화 중" · 데이터가 바뀐 책갈피는 「기억이 흐려짐」(BM13 — 불러오기 막힘)
- 불러오기 `Bookmarks.rewind`: 지금 루프를 `rewound`로 끝냄(`finish_day`) → 바탕 ①로 06:00 → 책갈피 순간까지 재현 → 요약 비교 → `Sim.rewind_to(지금 ①)`: 기억·대화 이력·스탯 기본값은 **지금 값**, 몸 상태(`health`·`drunk`·`fatigue`·`money`·`alert`)는 **책갈피 순간 값** (BM4) → 레일을 다시 만들어 06:00이 아니어도 그 단계 구간을 켬(`RailRunner.start_after_rewind`) → 대화 중이었으면 고른 경로대로 그 메뉴까지(`talk_restore` · BM9)
- 되감기는 재실행 기록에 `rewind`(그때의 ①)·`bookmark_save` 입력으로 남음 → 불러온 날도 이어하기·다음 책갈피가 같은 방식으로 재현됨. 저장 파일 `day.game0` = 그날의 바탕 ①
- **판단**: `rewind_to`에서 기억을 바꾼 뒤 분 시작 기록을 다시 찍음(`world.begin_minute`) — 조건식은 분 시작 기록을 읽어서, 안 찍으면 레일이 옛 단계(5)를 켬
- 화면 (`PlayText`): 상단 📖 버튼·[B] 키 → 책갈피 창(시간 멈춤 · 대화 창 위에도 뜸) — 칸마다 저장/덮어쓰기·불러오기·지우기 · 저장 막힘: 해금 전(BM12)·컷신·상황 행동(BM11)·하루 끝 · 불러오기 막힘: 레일 중엔 집중 모드가 `bookmark_load`일 때만(FO6) · 집중 모드 버튼 「📖 책갈피에 저장/불러오기」 → 창 (3D [E]도 같은 버튼) · 프로필 파일 `bookmarks`에 바로 씀(BM8)
- 되감기 연출 (`overlay = "rewind"` · BM6 · 그림 없이): "⏪ 되감기 — 루프 N 끝" + `mo001_wake` rewound 줄 + 시계가 06:00 → 그 순간까지 `bookmark_montage_sec`(4초) → 닫히면 대화 중이었으면 그 메뉴 · 3D는 `rewound` 신호로 필을 그 장소에 세움
- **06:00 기상 반응 (WK1·WK3)**: 지금까지 `mo001_wake`를 여는 곳이 없어 단계 5 해금 줄(BM12)이 돌지 않았음 → `Sim.begin_day()`가 06:00에 필의 반응을 대화로 엶(시간 안 흐름 · 맞는 줄이 없으면 안 엶) · 화면은 `_start_day`(새 게임이면 오프닝 컷신 다음) · 봇은 `run_day` 첫머리 · 책갈피 재현도 같은 자리. 단위 시험은 `play_wake = false`로 끔
- 레일 봇 (`RailBot`): 집중 모드 `bookmark_save`·`bookmark_load` → `sim.bookmark_req` → 시험의 처리기가 책갈피를 만들거나 불러옴 · `choose`: idle = 고를 수 있는 첫 선택지, ideal = 마지막 선택지 · `test_rail` 단계 5: ideal = 저장 1·불러오기 1 → 단계 7 자유 / idle = 늘 `*push`라 불러오기 3번 상한 뒤 again · 단계 6: 둘 다 끝까지
- 확인용 인자: `--bookmark`(1번 칸에 저장하고 창) · `--rewind`(되감기 연출)
- 시험 `test_save` 18개(+9): 책갈피 저장(잠김 → 해금 → 창 → 이름 · 레일 중 불러오기 막힘) · 파일 3칸 · 불러오기(루프 2 · `rewound` · 그 시각·장소 · `rail_stage` 6 · stage6 구간) · BM4 · 불러온 날 이어하기 · 대화 중 저장 → 그 대화에서 · BM13 · `rewind_to` 몸 상태 직접 · `talk_restore` 경로 직접 — 몸 상태 규칙·경로 복원을 끈 복사본에서 2개 실패

**G6b 정할 점 ⭐14** (2026-12-19 사용자 "추천대로 G6b 진행해줘")
1. 범위: 세상의 아이템(소지품·바닥·보관함) · 루프 초기화·`persist` 금고 · 조건식 실제 값 · NPC 아이템 행동 · 필 줍기·버리기·사용·장착 · 보관함(열기·꺼내기·넣기·따기·비밀번호) · 최종 스탯 · 소지품 화면 — 거래·상점·선물·훔치기·목격자는 G6c
2. 담는 자리 `Items` 한 곳: 소지품·장착·바닥 · 열쇠 = 지금 몸에 지닌 것 (보관함 속 열쇠는 안 쳐 줌)
3. 06:00마다 `item_init`대로 (`cond`는 그때 한 번) · `persist` 금고 내용물은 ①에 · 처음 내용물은 게임 시작 때 한 번
4. 최종 스탯 = 기본값 + 장착 보너스 + `stat_mod` 상태 보정 → 조건식 `id.스탯`이 최종값을 읽음 · `set`은 기본값
5. NPC `take`·`drop`·`give`·`equip`·`unequip`·`use` — `item_act_minutes`분 · 실패 코드 IA2 · 끝나는 순간 옮김 · 필이 먼저 하면 필이 이김
6. 주인이 보는 앞의 보관함은 G6b에서 회색 "주인이 보고 있음" (훔치기 판정은 G6c)
7. 보관함 화면 = 교환 화면 뼈대 (G6c가 거래·훔치기 모드를 더함)
8. 소지품 화면 임시 [I]·🎒 (시간 정지 · 장착/해제·사용·버리기 · 사용 시간은 닫을 때 한 번에) — 일시정지 탭은 G6f
9. 바닥 아이템: 텍스트 "놓인 것" [줍기] · 3D 작은 상자+이름표 · [E] 줍기 · 버린 자리 저장(SV4)
10. 장착 모습(3D 모델)은 나중 — 소지품 화면에 표시만
11. 필의 새 입력을 재실행 기록에 · 세상 요약에 아이템 · BM5 복제 방지
12. `has()`·`take` 실패로 흐름이 바뀌는지 하루 비교·레일 봇으로 확인
13. 새 시험 `test_item` + 화면 시험에 더함 · 끈 복사본 확인
14. 둘로: G6b-1 로직 → G6b-2 화면

**G6b-1 기록** (2026-12-19)
- `scripts/core/items.gd` (`Items`, `Sim.items`): `bag`(사람·보관함 → {아이템: 개수}, 장착품 제외) · `worn`(사람 → {슬롯: 아이템}) · `ground`(장소 → [{item, n, spot, x, z}]) · `from_keep`(필이 persist 보관함에서 꺼내 든 것 — BM5)
  - `reset(g)`: `item_init`대로 · 장소 holder = 바닥(spot이 `i_`가 아니면 `i_entry`) · `equipped` = 장착 · `cond_x`는 이때 한 번 · persist 보관함은 `g.boxes_seeded`면 ①의 `g.boxes`에서
  - `count`(소지품 + 장착) · `slots_used`(stack까지 한 칸 · 장착품 안 셈) · `capacity`(필 `phil_slots` · 보관함 `capacity` · 그 밖 무한) · `fits` · `add` · `remove`(모자라면 장착품을 풀어서) · `equip`(같은 슬롯은 소지품으로) · `unequip` · `put_ground` · `take_ground` · `has_key`(지금 소지품·장착품의 `key_for`) · `bonus` · `kept_boxes`
- 변환기: `item.bonus`·`stat_mod.bonus` → `bonus_x` [[스탯, 정수]] · `item.use_effect` → `use_effect_x`(효과 모양) — `rails.add_item_rewrites`
- `WorldState.has_key` → `Items.has_key` (처음 배치표 열쇠 표 `keys` 없앰) · `doors`에 보관함 잠금(`lock_init`, 매 루프)
- `GameState.boxes`·`boxes_seeded` (① 저장 · 데이터가 바뀌면 없어진 보관함·아이템은 버림 SV6) · `finish_day`가 금고 내용물을 넘김(사망도 PB10) · `end.스탯` = 최종값
- 최종 스탯 `Sim.stat(who, 스탯)` (CB4): 기본값 + 장착 보너스 + `stat_mod`(조건 참) → `stat.csv` min~max · 조건식 `v(id, 스탯)`이 이 값을 읽음 · 상태 보정 조건 안에서 읽는 스탯은 보정 없이(고리 방지) · `ExprEval.run`이 식 안의 식 뒤에 `_me`를 되돌림
- NPC 아이템 행동 (`RoutineRunner._begin_item`·`_finish_item`): 사전 실패 → `item_act_minutes`(use는 `use_minutes`) 뒤 옮김 · 바닥 take는 처음 놓인 것부터 · drop은 행의 spot이 `i_`면 그 자리 · give는 필이 가득 차면 발밑 · use는 효과를 자신에게(mem 효과는 오류 IA6) · NPC가 persist 보관함을 쓰면 오류(PB8) · `lock`·`unlock`이 보관함도 (seal은 오류 BX6)
- 필 입력 (`Sim`, 모두 재실행 기록): `phil_pickup`(0분 · 가득 차면 안 주움) · `phil_drop(item, x, z)`(3D 자리 · 텍스트는 `i_entry`) · `phil_equip`·`phil_unequip`(0분) · `phil_use`(효과 · 1개 소모 · `use_minutes` 행동 중 · 집중 모드면 막힘) · `box_block` · `phil_box_unlock(box, key|pick|code)`(열쇠 0분 · 따기 최종 손재주 ≥ `lock_level` `pick_minutes` · 비밀번호 `unlock_cond` `box_minutes`) · `phil_box_move(box, 꺼냄, 넣음)`(칸 · `no_keep` · 장착품은 풀어서 · `box_minutes`)
- 행동 대상 `target = item` = 이 장소 바닥 + 필의 소지품 · `player_action`의 `item` 칸이 있으면 그 아이템이 있어야 보임
- 세상 요약에 아이템 · `rewind_to`: persist 보관함 = 지금 값 · 그 순간 거기서 꺼내 든 것은 소지품에서 뺌 (BM5)
- **판단 (결정 대기 1 → ✅ system BX6 예외로 반영)**: 차(`vehicle`) 안 보관함은 바로 붙은 장소에서도 차 문이 열려 있으면 손이 닿음 (`Sim.box_near`) — `npc_011` 브루스가 차 밖(`piano_acad_front`)에서 돈가방 칸을 꺼내고 넣는데 BX6 "같은 장소"면 `far`로 실패해서. 필도 같은 규칙
- 실제 하루: 브루스 돈가방 검사 3번(11:40 · 11:47 · 18:03) 성공 · 하루 비교 117 그대로 · 레일 봇 단계 1~7 그대로 (`has()`가 실제 값이 되어도 막힘 없음) · 프랭크 야구 카드 줍기(`npc_007`)는 그 갈래를 안 타서 이번 하루엔 안 나옴
- 데이터에 `no_keep` 아이템이 아직 없어 PB6은 코드만 (시험 없음)
- 시험 `test_item` 29개: 처음 배치·조건식(has·equipped·key·보관함 상태) · 최종 스탯(장착·취함·자름) · 열쇠는 몸에 지닌 것 · NPC 행동(끝나는 순간 · 필이 먼저 · give 발밑 · equip·use · 잠김·far·unlock 뒤 take · PB8) · 필 조작(줍기·장착·버리기·사용·한도·item 칸) · 보관함(잠김·따기·꺼내고 넣기·주인 · 비밀번호·칸) · 루프 넘기기 · 재현 · BM5 · 실제 하루 — 열쇠·바닥 줍기·금고 넘기기·장착 보너스를 끈 복사본에서 9개 실패

**G6b-2 기록** (2026-12-19)
- 텍스트 화면 "놓인 것" 줄 (`PlayText._fill_things`): 이 장소 바닥 아이템 [✋ 줍기 — 이름 ×n] · 손 닿는 보관함 [🗄/🔒 이름 열기] (`near_boxes` — 차 안은 열린 문 앞에서도) · 3D에서는 [R] 목록 안에만
- 소지품 창 (`open_bag` · [I] 키 · 위쪽 🎒 버튼 · `item_open = "bag"` — 떠 있는 동안 시간 멈춤 · 3D 걷기 잠금): 칸 수·돈(MO2 `n,000원`) · 장착품 [해제]·[버리기] · 소지품 [장착]·[사용 (n분)]·그 아이템을 쓰는 `player_action`·[버리기] · 장착·버리기는 창 그대로, 사용·행동은 창을 닫고 시간이 흐름(PI3) · 3D 버리기 = 필 발밑 x·z
- 보관함 창 (`open_box` · 교환 화면 뼈대 — 왼쪽 필 · 가운데 옮길 것 · 오른쪽 보관함): 누르면 옮길 목록에 하나씩 · ✕로 빼기 · 칸 수 표시·넘치면 확정 꺼짐 · `no_keep`은 persist에 회색 · [확정 (box_minutes분)] → `phil_box_move` · 잠김이면 [🔑 열쇠로 열기]·[🔧 자물쇠 따기 (손재주 n / 기준 · 5분)]·[🔢 비밀번호 입력] (모자라면 회색 이유) — 열쇠는 창 그대로, 따기·비밀번호는 창을 닫고 시간이 흐름 · 주인이 보는 중·멀리 있음이면 이유만
- 3D (`Play3D`): 바닥 아이템 = 노란 작은 상자 + 이름표 (`sync_items` — 바뀔 때만 다시 놓음 · 버린 자리 x·z, 아니면 아이템 spot · 같은 자리에 여럿이면 옆으로) · [E] 순서 = 집중 → 말 걸기(50) → 줍기(45, NEAR_SPOT 2 m) → 보관함 열기(spot 근처 · **판단**: 순위 값이 없어 줍기 다음) → 기다리기 → 잠 → 문 앞 행동 · 창이 떠 있으면 [E]·걷기 없음
- **판단**: 06:00 기상 반응이 말 없는 줄(깨어나는 동작만)뿐이면 창을 열지 않음 — 자유 단계에서 빈 대화 창이 뜸 (동작은 3D 연출 몫)
- 확인용 인자 `--bag`(보기용 아이템을 넣고 소지품 창) · `--box 보관함id`(그 장소로 옮겨 보관함 창)
- 시험: `test_play` +4 (놓인 것 줍기 · [I] 창 시간 정지·장착·버리기·사용 · 보관함 잠김 → 열쇠 → 꺼내기·넣기 · 돈 표시) · `test_play3d` +3 (바닥 상자 자리 · [E] 보관함 열기·줍기 · 발밑에 버리기) · `test_save` +1 (줍기·버리기 이어하기) — 시간 정지·발밑 자리를 끈 복사본에서 각각 실패

**G6b 결정 대기 ⭐**
| # | 내용 | ⭐ 추천 |
|---|---|---|
| 1 | ✅ (2026-12-19 ⭐대로 — system BX6에 반영) BX6은 "보관함은 같은 장소"인데 `npc_011` 브루스는 수송차 밖에서 돈가방 칸(`box_cash_truck_cargo`)을 씀 | 차(`vehicle`) 안 보관함은 바로 붙은 장소에서도, 차 문이 열려 있으면 (트렁크) — system BX6에 한 줄 더함 (지금 코드는 이대로) |

**G6c 정할 점 ⭐14** (2026-12-19 사용자 "추천대로 진행해줘")
1. 범위: 거래(개인·상점·영업 외 협상) · 선물 · 훔치기·몰래 넣기 · 보관함 주인 앞(BX9) · 목격자 판정(자물쇠 따기 포함) · 내장 반응(들킴·봄·깨움) · 돈가방 털기 · 은신 성장·성장 한도 — 엿듣다 들킴은 G6e · 전투 목격은 G6d
2. 열기: 텍스트 사람 버튼 옆 [거래]·[훔치기] · 3D [R] 목록 ([E] 대표 = 말 걸기 50 > 거래 40 > 훔치기 10)
3. 거래 규칙 system 그대로 (TD1~TD7 · SH4~SH14 · XC4)
4. 선물 (PI5) — 이동 목록에서 [선물] → `gifted(아이템, 대상)` · `no_sell`은 불가
5. 훔치기 경계 게이지 (ST1~ST10) — 능력 = (손재주 + 은신) ÷ 2 · 넘어도 실행 가능 → 즉시 들킴 · 자는 피해자 × 50%
6. 목격자 판정 (WT1~WT9) — 미리 🟢🔴
7. 내장 반응 — 효과 + bark `bk{번호}_caught`·`_saw`·`_woken` + `acted`·`saw` 기록 → 그다음은 트리거
8. 돈가방 털기 = NPC가 `drop`으로 내려놓은 바닥 아이템에 주인을 남기고, 필이 주우면 훔치기 (목격자 판정 · 주인도 목격자)
9. 필의 버리기·줍기도 `acted(drop|pickup, 아이템)` (G6b 빈틈)
10. 돈가방을 훔치는 순간 은신 +3 · GR1~GR3를 모든 필 성장에 (루프당 +3 · 상한 `phil_cap`) · 스탯 화면(GR4)은 G6e
11. 확정 뒤 `trade_minutes`·`steal_minutes` · 대상 노드는 말 걸기 규칙
12. 재실행 기록·세상 요약에 거래·훔치기·협상 · 재고·성장량·관계
13. `test_trade` · 실제 털기 장면
14. 둘로: G6c-1 로직 → G6c-2 화면

**G6c-1 기록** (2026-12-19)
- 새 파일 `scripts/core/trade.gd` (`Trade`, `Sim.trade`) — 규칙과 상태 · 필 입력(재실행 기록)은 `Sim.trade_open`·`phil_trade`·`phil_steal`·`phil_negotiate`
  - 상점: `shop_open`(판매자 한 명이 그 장소 + cond) · `shops_of(npc)` = 그 NPC가 판매자인 상점마다 {open, closed_talk, goods} · 재고는 매 루프 · 가격 = 상품 price(비면 기준) × `price_pct`
  - 거래 `do_trade(npc, moves)` — moves = [{item, n, dir: buy·sell·gift, shop}] · 돈이 모자라면 거절(필·NPC 따로 · 상점 돈 무한) · 장착품 사기 × 200% · 팔기 × 50% 버림 · 상점은 파는 물건만 사들임 · 선물은 돈 없이 + `gifted` · 확정 뒤 `trade_minutes` · 대상 묶임(`hold` — absorb·pause 말 걸기와 같게)
  - 훔치기 `do_steal(victim, take, slip)` · 미리 보기 `preview` = {현재·예상·실제(자면 × 50%) 경계, 능력, 들킴, 목격자} · 경계는 올라간 채 남음(ST6) · 들키면 `react caught`
  - 목격자 `witnesses(값, 피해자)` — 같은 공간 · 보이는 · 깨어 있는 NPC(라디오·마못 제외) · 관찰력 + 값 × 50% − 대화 중 30 > 필 은신이면 봄
  - 내장 반응 `react(who, caught|saw|woken)` — 신뢰·분노·경계 + bark 기록(`trade.reacts`) · woken은 1분 깨어 있다가 남은 잠으로 (`ActorState.woke_until`)
  - 성장 `grow(스탯, n)` — `Effects`의 필 스탯 증가가 모두 여기로 · combat·skill만 루프당 `grow_cap_per_loop` · 상한 `phil_cap`(변환기 `phil_cap_x`) · 막히면 `trade.notes`에 힌트 문구
- **판단**: 필 입력은 분 처리 사이에 오므로 목격자는 **지금 상태**(public_state)로 판정 — snap은 지난 분 시작이라 1분 늦음 ("확정한 분의 시작 상태" WT5 = 지금 상태)
- **판단**: 주인 있는 바닥 아이템을 주우면 훔치기 — 주인 손에 없으니 경계 게이지는 없고 주인도 목격자로 셈 · 주인이 보면 들킴(caught) · 줍기는 `steal_minutes`
- **판단**: 보관함 판정은 주인이 있고 필 것이 아닐 때만 (주인 없는 보관함은 범행이 아님) · `player_action`의 stealth 행동은 모두 `pick_witness_cost` (break_van 포함) · `always` 행동은 saw만 기록하고 saw_crime 반응은 안 함 (전투 목격은 G6d CB9) · 자는 사람은 보지 않고 깸(WT10)
- **고친 것**: 관계 값이 relation.csv에 없는 쌍이면 0이었음 → stat.csv 기본값(신뢰 20) — `WorldState.rel_get`·`rel_add` · 조건식 `rel()`·효과도 이것을 씀 (거래 신뢰 문턱 10이 모두를 거절했을 것)
- 필의 버리기·줍기 → `acted(drop|pickup, 아이템)` (프랭크 야구 카드 트리거가 이것을 봄)
- 변환기: `stat.phil_cap` → `phil_cap_x` [{n, cond_x}] · `shop.price_pct` → `price_pct_x` {cond_x, a, b} (CSV 모양은 그대로)
- **실제 털기** (`test_trade` 12): 11:43 프랭크 곁에 야구 카드 → 트리거 `card` → 넋 놓음(관찰력 −100) · 11:46(11:45 분 뒤) 브루스·토미 대화 중 → 줍기 → 목격 프랭크 30·토미 30·브루스 30 ≤ 은신 30 = 모두 못 봄 · 은신 30→33 · 11:47 브루스 take 실패 → 12:00 `truck_robbed` — **여유 0** (어두운 외투 +10이면 여유 10)
- 시험 `test_trade` 29 · 끈 복사본(목격 · 대화 감점 · 성장 한도 · 바닥 훔치기 · 경계 게이지) 각각 실패 · 기존 시험 12종 그대로 (test_item BX9 시험만 새 규칙으로)

**G6c-2 기록** (2026-12-19)
- 사람 줄: 💬 말 걸기 옆 [💰 거래]·[🕶 훔치기] (NPC만 · 집중 모드에서는 숨김 · 3D는 [R] 목록에 그대로) — [E] 대표는 말 걸기 그대로 (XC1 순위)
- 교환 화면 = 아이템 창의 새 모드 (`item_open = "trade:인물"`·`"steal:인물"` — 떠 있는 동안 시간 멈춤 · 3D 걷기·[E] 잠금)
  - 거래 (`_render_trade`): 왼쪽 필 소지품 [→ 팔기 n원]·[→ 선물만]·회색 [불가](no_sell) · 오른쪽 상대 소지품(장착품 표시 · 가격 없으면 "팔지 않음") + [상점] 칸(가격·남은 개수) · 영업 외면 "영업 종료" + [💬 협상하기] · 가운데 이동 목록(✕ 하나 빼기 · [🎁 선물로]↔[💰 팔기로]) · 필이 냄/받음 · 칸 · 돈·칸이 모자라면 확정 꺼짐 + 이유
  - 팔 때 그 상대의 열린 상점이 그 물건을 사들이면 상점에(돈 무한) · 아니면 개인에게 (TD5)
  - 훔치기 (`_render_steal`): 오른쪽 상대 것(장착품 회색 "어려움") · 왼쪽 필 것(몰래 넣기) · 가운데 게이지(막대 + "경계 a → b / 능력 c" · 자면 × 50% 표시) · 넘으면 빨간 경고 + [확정 — 들킴]
  - 목격자 줄 `_witness_line` — 🟢 못 봄 · 🔴 봄 · 필 은신 (WT6) · 보관함 창(주인 있는 보관함)·자물쇠 따기 버튼 옆에도
  - 협상: 창을 닫고 대화 → 대화가 끝나면 거래 창을 다시 엶 (성공이면 상점 칸이 열린 채 · 실패면 개인 거래 · SH10)
- 기록 창: 내장 반응 bark "❗ 올리브: …" · 성장 막힘 힌트 "💭 오늘은 더 늘지 않는다"
- 확인용 인자 `--trade 인물`·`--steal 인물` (`--to`와 함께 — 그 사람 곁으로 옮겨 엶)
- **판단**: 🤝·🫳은 글꼴에 없어 빈칸으로 보임 → 💰·🕶
- 시험: `test_play` +4 (거래 상점 사기·돈 모자람 · 선물 · 훔치기 들킴 경고 · 협상 → 다시 열림) · `test_play3d` +1 ([R] 목록 교환 버튼) — 들킴 경고·다시 열기를 끈 복사본에서 각각 실패

**G6c 결정 대기 ⭐**
| # | 내용 | ⭐ 추천 |
|---|---|---|
| 1 | 레슨 성장 `lesson_piano_gain`·`lesson_sculpt_gain` 5가 루프당 한도 `grow_cap_per_loop` 3에 잘림 (GR2는 모든 combat·skill 증가에 적용) — 레슨 한 번 = 3, 그 뒤 연습은 0 | 둘 다 임시값이라 코드는 GR2 그대로 두고 밸런스 때(②) 정함 — 고칠 점 모음에만 올림 |
| 2 | 돈가방 털기 판정 여유 0 (목격 수치 30 = 은신 30) — 처음 은신으로 딱 성공 | 의도로 둠 (토미 틈 + 카드 두 겹을 맞추면 성공 · plan 8.3) · 값은 ②에서 |

**G6d 정할 점 ⭐12** (2026-12-19 사용자 "추천한 대로 진행해줘")
1. 범위: 때리기·밀치기 · 맞은 반응 · 실시간 전투(피해·방어·회피·항복) · 기절(필·NPC) · `fighting()` · 전투 중 시계 20% · 스스로 죽음·사고 사망 → 06:00 — 취해 쓰러짐(`passed_out`)은 제외
2. 전투 모델 = 합 단위 (한 합 = `ai_attack_sec`초 · 1분 = 30합) · 필 입력 한 합씩 · NPC 공격/방어는 고정 시드 · 합 선택을 재실행 기록에
3. 텍스트: 전투 창 [공격]·[방어]·[피하기]·[가만히] · 체력 바
4. 3D: 같은 합을 실제 시간으로(시계 20%) · [F] 공격 · [G] 방어 · [Space] 회피 · 머리 위 체력 바
5. 맞은 반응 = 내장 행을 트리거 call로 (priority 50) · 맞섬 fight · 도망 집 · 웅크림 10분 → return
6. 전투 끝(CB6) lost·fled·timeout · 항복 · 필 건강 0 → punched · 벗어나면 fled
7. 기절 뒤 건강 10 (임시) · NPC 쓰러짐 30분 · config 추가 · `{id}_knocked_out`
8. 전투 중 소지품·잠·거래·말 걸기 막음 · `fighting()` 실제 값
9. 스스로 죽음 = 행동 줄 끝 [⚠ …] + 확인 창 (원형 메뉴는 G6f) · 화면을 끊고 소리 → 06:00 · suicide / 사고 died · 남은 시간 진행 없음
10. 전투 목격 = 기존 `saw` (always) 그대로
11. `test_combat` · 하루 비교·레일 봇·끈 복사본
12. 둘로: G6d-1 로직 → G6d-2 화면

**G6d-1 기록** (2026-12-19)
- 새 파일 `scripts/core/combat.gd` (`Combat`, `Sim.combat`) · 필 입력 `Sim.phil_strike`·`phil_combat`·`phil_end` · 화면용 `phil_strikes`·`phil_end_options`
- 내장 반응 행: NPC마다 루틴 복사본 끝에 5행 (`on__fight` fight phil · `on__flee` move 집 · `on__cower` stay · `return` · `on__ko` sleep) — `Combat.react`가 트리거 `_fire`로 call (priority `react_priority` · 쓰러짐은 +1·force) · 이벤트 시트에는 안 붙임
  - 도망 목적지 = 집 · 이미 집이면 첫 이웃 장소 (임시 CB1)
- 전투: fight 노드가 `combat.start` → 노드는 `combat.result`(won·lost·fled)나 duration(`fight_minutes`) 끝(timeout)을 읽음 · 합은 필 입력(`phil_round`)이 하나씩 · 분 처리 `fill_minute`이 남은 합을 가만히로(노드 실행 전) · 필이 장소를 벗어나면 fled
  - 합: NPC 방어 확률 = `ai_guard_pct` + (NPC 민첩 − 필 민첩) ÷ 2 (0~90) · 시드 = 루프·인물·합 번호 문자열 해시 · 공격 = 피해(CB5) · 방어 = ÷ `guard_div` · 회피 = 받는 피해 0(필은 공격 안 함)
  - **판단**: 연타는 피해만 매번, 행 효과(`punch` effect)·`acted`·`saw`는 분마다 한 번 (PA6)
  - 끝: NPC 건강 0 → 쓰러짐 · 건강 ≤ 30 + 용기 < 50 → 항복 · 필 건강 0 → `punched` (건강 `ko_wake_health`)
  - **판단**: NPC는 쓰러지는 순간 건강을 `ko_wake_health`로 (누워 있는 동안 다시 맞아도 또 쓰러지지 않게) · 다른 트리거가 싸우는 NPC를 끊으면 전투도 끝 (CB6 프랭크 개입)
- 전투 밖 타격 `strike`: 효과·피해 → 자던 NPC면 깸 → 건강 0이면 쓰러짐 · 아니면 맞은 반응 (이미 반응 중이면 그대로) · 싸우는 상대를 치면 공격 한 합
- 전투 중 막힘: 말 걸기·소지품(아이템 조작)·거래·훔치기·기다리기 (잠은 데이터 cond `!fighting(phil)`)
- 죽음: `Sim.end_reason` — 스스로 죽음(SD · cond·item이 맞을 때만 보임) · 사고 situation `ends_loop died` · 그 자리에서 `step()`이 멈춤 → `finish_day`가 그 이유를 씀 (`ends()` 셈)
- `ActorState.fighting` · 조건식 `fighting(a)` (분 시작 기록) · `saw_always` 함수로 뺌 (전투·행동이 같이 씀)
- **알려 둘 것**: 프랭크를 때리면 프랭크도 `saw(frank, punch)`가 됨(맞은 사람도 그 자리) → 싸움이 끝난 뒤 `stop_fight` 연행 — 경찰을 친 결과로 자연스러워 그대로 둠
- 시험 `test_combat` 19 · 끈 복사본(맞섬 · 분 채우기 · 방어 · 그 자리 끝 · 항복) 각각 실패 · 기존 13종 그대로 · 하루 비교 117/0

**G6d-2 기록** (2026-12-19)
- 사람 줄: NPC·동물마다 `Sim.phil_strikes()`의 [👊 주먹]·[✋ 밀치기] (집중 모드면 숨김) · 전투 중에는 말 걸기·거래·훔치기 꺼짐 · 싸우는 상대 말고는 타격 꺼짐
- **판단 — 텍스트 전투는 합마다 멈춤**: 전투 창이 떠 있는 동안 시간 멈춤(`fight_waiting`) · 버튼 한 번 = 한 합 · 이번 분의 합(30)을 다 쓰거나 승부가 나면 1분 진행 (실시간으로 두면 1분 = 7.5초 동안 30합이 지나가 텍스트로는 고를 수 없음) · 갈 곳 버튼으로 걸어 나가면 시간이 흐르고 fled
- 전투 창(행동 줄 맨 앞): "⚔ 상대와 싸우는 중 · 필 체력 바 · 상대 체력 바 · 이번 분 n/30합" + 버튼 넷 · 전투 중에는 다른 행동(기다리기·잠·상호작용·스스로 죽음) 숨김 · 책갈피 저장 막힘
- 3D: 한 합 = `sec_per_min` ÷ 속도 × 100 ÷ `combat_clock_pct` ÷ 30 = 0.25초(×1) · 합마다 그때의 입력 — [F] 공격·[Space] 피하기(다음 합 한 번) · [G] 누르는 동안 방어 · 없으면 가만히 · 상대와 `flee_distance`(15)m 넘게 떨어지면 `phil_combat("flee")` (재실행 기록에 남음) · 안내 줄 "⚔ [F] 공격 · [G] 방어 · [Space] 피하기"
- 머리 위 체력 바(Label3D `Hp` — 싸우는 둘만) · 건강이 줄면 캡슐을 0.25초 흔듦 (회색 박스 연출)
- 기록: 피해가 난 합과 끝(기절·항복·쓰러짐·fled)만 "⚔ …"로 화면 기록에 (빈 합 생략) · 합 기록의 선택은 한국어(공격·방어·피하기·가만히) · id는 화면에서 이름으로
- 맞음 bark: 주먹이면 내장 반응 `bk{번호}_hit` (dlg 시트 20명분) → "❗ 인물: …" (G6d-1에서 빠졌던 것 · `Trade.react` 종류 hit)
- 스스로 죽음: 행동 줄 끝 [⚠ 이름] (cond·item 맞을 때만) → 확인 창(시간 멈춤 · [정말 한다]·[닫기]) → "…… {journal}" → 하루 끝 창 "스스로 끝냄 — 화면이 끊기고 아침이 옴" · 사고 사망은 "죽음 — …"
- 확인용 인자 `--fight 인물` (곁에서 주먹 → 전투 창) · `--end 행동` (확인 창)
- 시험: `test_play` +2 → 36 (전투 창·스스로 죽음) · `test_play3d` +2 → 30 ([F]·체력 바·15m 벗어남) · 끈 복사본(전투 멈춤 · 15m 벗어남) 각각 실패 · 14종 모두 통과 · 하루 비교 117/0

**G6e 정할 점 ⭐13** (2026-12-19 사용자 "추천대로 진행해줘")
1. 범위: 말풍선(로직·화면) · 그래픽 노블 엿듣기(들키기·끼어들기) · 일지 기록·화면 · 스탯 화면 · 책갈피 이름 = 일지 마지막 줄 · 되감기 몽타주 (G6a 미룬 것) — 얼굴 그림·말풍선 겹침 연출은 제외
2. 말풍선 시간표: ov는 노드 시간에 퍼센트 배치(pct · 빈칸 글자 수 비율) · 갈래는 노드 시작 때 한 번 · mo는 자기 길이(한 줄 30초 · loop 반복)
3. 들음: 분 처리 끝에 필이 같은 공간(RM9)이면 그 분의 줄 → mem·대사 일지 · 자는 중·봉인 중은 못 들음
4. 비밀 대화는 「(소곤소곤……)」만 · 기억·일지 없음 (OH11)
5. 그래픽 노블 진입: 사람 줄 [👂 엿듣기] + 참여자 🟢🔴 · 들어가는 순간 판정 · 들키면 끊김·bark·신뢰·saw eavesdrop·노드 overheard
6. 그래픽 노블 창 = TalkPanel · 앞부분 흐리게 · 지금 줄부터 [다음] · [나가기]·[끼어들기] · 시간 정지 · 나오면 읽은 만큼 한 번에
7. 재실행 기록 `phil_overhear`·`phil_overhear_done(n)`
8. 일지 출처: 노드(JN1) · 대사 · 행동(PA8) · 스스로 죽음(SD7)
9. 일지 저장: `GameState.journal` · 세이브 버전 올림 · JN15
10. 일지 화면 [📔 J] — "N번째 아침" 탭 · 오늘 맨 앞
11. 스탯 화면 [📊 K] — 필 스탯만 · 값/상한 · 오늘 +2/3 · 관계는 안 보임
12. 3D: 머리 위 말풍선 · 엿듣기는 [R] 목록에서만
13. 시험 `test_overhear`·`test_journal` · 하루 비교 · 셋으로 나눔 (G6e-1 → G6e-2 → G6e-3)

**G6e-1 기록** (2026-12-19)
- 새 파일 `scripts/core/overhear.gd` (`Overhear`, `Sim.overhear`) · 필 입력 `Sim.phil_overhear(인물)`·`phil_overhear_done(n, 끼어들기)` · 필 행동 `overhear`(엿듣는 중 · `phil_block`) · 대사 실행기 `played`(지나온 줄)
- 시간표는 분 처리 끝(`minute_end` · 노드 실행·위치 맞춤 뒤)에 만듦 — 노드가 막 시작했으면 그때, pc·시작 시각이 바뀌면 다시 · talk 노드는 이미 돌린 `a.ov` 경로, 다른 노드(stay·move·wait_until)는 엿듣기 전용으로 한 번 돌림(**판단**: 효과는 쓰지 않음 — NPC끼리 대화 효과는 talk 노드만 DC1)
  - 노드 끝 = `busy_until`(걷기면 `leg_end`) · 모르면 줄 수 ÷ `dlg_lines_per_min`
- **들음은 플레이어 모드에서만** (idle·follow 대역 필은 듣지 않음 → 하루 비교 117/0 그대로) · 같은 공간 = 지금 상태의 `_spot` 같음(같은 길 포함) · 깨어 있고 그래픽 노블 중이 아님
- 들은 줄: mem(쓴 사람 = 대화 주인) · 대사 일지 → `Sim.journal_add`(시각 = 노드 시작 JN11 · 같은 줄은 한 번 JN13) — 일지 화면·저장은 G6e-3 · 같은 줄은 `heard`로 한 번만 (마사·노라가 같은 퀴즈 대화를 가져도 한 번)
- 그래픽 노블: `targets()` = novel · 같은 공간 · 끝나지 않은 대화 · 참여자마다 알아챌지(OH3 관찰력 − 30 + secret > 은신 · 자는 사람 빼고 OH10)
  - **판단 — 참여자(OH2)** = 주인 · 공동 구간 참여자 · talk 상대 · **대사에서 말하는 인물 중 그 자리에 있는 NPC** (수송차 프랭크는 브루스의 공동 구간이 아니라 따로 서 있음 → 대사 화자로 잡음)
  - 들킴: 알아챈 사람마다 신뢰 `listen_trust` · `saw(참여자, eavesdrop)` · 내장 반응 bark `bk{번호}_noticed` · 주인 노드 실패 `overheard` (기본 처리 OH12) · 내용 없음
  - 들어감: 지금 분부터의 줄(`first`) · 앞 줄은 흐리게(말풍선으로 들었으면 표시) · 나옴: 읽은 n줄의 mem·일지(비밀도) → 다음 줄이 오는 분(끝까지면 노드 끝)까지 엿듣는 중 · 끼어들기는 시간 없이 `player_talk(주인)` → 노드의 talk_id
- **발견**: 엿들어야만 얻는 기억 9개(`frank_crush`·`ned_fired`·`bruce_dream`·`lucy_dream`·`quiz_answers`·`nora_tire_seen`·`rita_toast`·`safe_echo`·`bookmark_unlocked`(이건 필 혼잣말로 이미 얻음))가 그동안 게임에서 얻을 수 없었음 → 이제 얻음
- 시험 `test_overhear` 13 · 끈 복사본(소곤소곤 · 알아챔 · 읽은 시간 · 말풍선 듣기) 각각 실패 · 기존 14종 그대로 · 하루 비교 117/0

**G6e-2 기록** (2026-12-19)
- 텍스트: 필에게 들린 말풍선을 기록에 "🗨 인물: 대사" (비밀은 「(소곤소곤……)」 흐린 색) · 사람 줄 주인 옆 [👂 엿듣기 🟢브루스 🔴프랭크] (집중 모드·전투 중 숨김 · 빨강이어도 누를 수 있음 OH5)
- 누르면: 들킴 → "❗ 엿듣다 들켰다 — 대화가 끊김" + 알아챈 사람 bark · 열림 → `overlay = "overhear"`(시간 멈춤) · `TalkPanel.open_overhear` — 제목 "👂 엿듣기 — 참여자" · 앞부분은 말풍선으로 들은 줄만 흐리게(못 들었으면 「(앞부분은 놓침)」 한 번) · [▶ 다음] 한 줄씩 · [나가기](다 읽으면 [닫기]) · 노드에 talk_id가 있으면 [💬 끼어들기]
- 닫으면 `phil_overhear_done(읽은 줄, 끼어들기)` → 끼어들기면 대화 창이 이어서 열림 · 아니면 엿듣는 분까지 한 번에 (`skip_blocked_time`에 `_overhearing` · 상태 줄 "👂 엿듣는 중 ~HH:MM")
- 3D: 인물 모양에 Label3D `Bubble`(머리 위 3.0m) — 지난 분에 들린 줄을 그 분 동안 말하는 사람 위에 (한 사람에 마지막 줄) · 엿듣기는 [R] 목록의 사람 줄에서
- 확인용 인자 `--overhear 인물` (곁으로 옮겨 2분) · `--overhear-open` (은신 50으로 창을 엶)
- 시험: `test_play` +1 → 37 (말풍선·🟢🔴·창·frank_crush·한 번에) · `test_play3d` +1 → 31 (머리 위 말풍선) · 끈 복사본(엿듣는 시간 넘기기 · 3D 말풍선) 각각 실패 · 15종 모두 통과 · 하루 비교 117/0

**G6e-3 기록** (2026-12-19)
- 일지 한 줄 = `{time, place, who, text}` · `Sim.journal_add(시각, 누구, 문장, 열쇠)` — 같은 열쇠는 한 루프에 한 번(JN5·JN13) · **플레이어 모드에서만**(대역 필은 안 씀) · 시간 순은 `Sim.journal_sorted`(같은 시각은 기록 순 JN2)
- 출처 넷:
  - 노드(JN1): 분 처리 끝 `_journal_watch`가 일지 칸 있는 노드를 같은 공간에서 진행 중이면 `jn_seen` 표시 · 필 대상 노드(interrupt·escort·command 등)는 시작 때 표시 · `RoutineRunner._success`에서 표시됐거나 지금 같은 공간이면 기록(0분 행동 포함 JN6) · 시각 = 노드 시작 · **판단**: 공동 구간 참여자의 `join` 행 일지는 쓰지 않음(주관자 것만 JN4 — gather 대기 중 예외는 다음에)
  - 대사(JN9~JN11): 필과의 대화가 끝날 때 지나간 줄의 journal (시각 = 대화 시작) · 엿들은 줄은 G6e-1 그대로(JN12)
  - 행동(PA8): `_do_act`(행동·상황 행동)·타격 — `{target}` → 이름 (`Sim.journal_text`)
  - 스스로 죽음(SD7): 하루가 끝나는 순간 마지막 줄 (사고 사망은 상황 행동이 이미 씀 → 두 번 안 씀)
- 저장(JN7): `GameState.journal`에 하루 끝(`finish_day` — rewound 포함)마다 그 루프 줄을 `loop`와 함께 · `to_dict`·`from_dict` · `SaveStore.VERSION` 2 (옛 저장은 빈 일지) · 진행 중인 오늘은 재현으로 다시 만들어짐
- JN15: `Sim.rewind_to`(재실행 기록에 이미 남는 입력)에서 오늘 일지를 비우고 첫 줄 "기억을 따라 HH:MM까지 같은 하루를 보냈다" · 재현 구간 줄은 `journal_replayed`로 옮겨 몽타주에만 (이어하기·다음 책갈피에서도 같은 자리에서 다시 일어남)
- 화면: 상단 [📔 일지 [J]]·[📊 스탯 [K]] · 창이 떠 있는 동안 시간 멈춤 · 일지 = 탭 "N번째 아침"(오늘이 맨 앞 · WK12) + "HH:MM 장소 — 문장" · 스탯 = 필 스탯만 그룹별(마음·몸·전투·기술·자산) "값 / 상한" · 전투·기술은 오늘 성장 "(오늘 +2/3)" · 상한 0이면 "아직 배우지 않음" · 관계(NPC 마음)는 안 보임
- 책갈피 이름에 그 순간 일지 마지막 줄 「…」(24자) · 되감기 몽타주에 시계와 함께 재현 구간 일지 줄이 지나감(최근 5줄)
- 확인용 인자 `--journal` · `--stats`
- 시험 `test_journal` 9 · `test_play` +2 → 39 · 끈 복사본(노드 일지 · JN15 · 루프 일지 저장 · 오늘 탭) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0

**G6f 정할 점 ⭐12** (2026-12-19 사용자 "추천대로") — 1 범위(하루 끝·엔딩 연출·크레디트 · 일시정지 메뉴 · 설정·키 · 타이틀 설정·엔딩 목록 · 3D 원형 메뉴 · 사망 연출 · `passed_out` / chaos 봇은 G6g) · 2 끝 방식별 연출 + 시계 장면(소리는 글귀) · 3 `passed_out` = day_end에 상황 행동 중 · 4 엔딩 아침 = `end_radio` → 엔딩 컷신(끝난 하루 상태로 판정) → 크레디트 · 5 크레디트 임시 글(이름은 지어내지 않음) · [이어서 놀기] = 다음 루프 06:00 · [처음부터] = 타이틀 프로필 화면 · 6 엔딩 목록 = 세 프로필 합침 · 못 본 것 ??? · 7 키는 InputMap으로 · 8 설정 `user://settings.cfg`(음량 셋 · 전체 화면 · 글자 크기 · 키 바꾸기 겹치면 맞바꿈 · 기본값) · 9 일시정지 메뉴 = [Esc]·[☰] · 탭(일지·스탯·소지품·책갈피·설정) · I·B·J·K는 그 탭 · 10 3D 원형 메뉴 = [R] 가까운 대상 · 없으면 목록 창 · 11 스스로 죽음은 목록 창 행동 줄 끝 그대로 · 12 G6f-1·2·3으로 나눔
- 소리 파일이 아직 없음 → 음량은 값 저장·오디오 버스만 (들리는 차이 없음)

**G6f-1 기록** (2026-12-19)
- `GameState.finish_day`: 이유가 비었고 필이 상황 행동(`execute`) 중이며 자는 중이 아니면 `passed_out` (엔딩 판정 대상 ED3)
- 하루 끝(`_end_day`) → `end_fx_stage` 0 끝 효과(덮개가 이유별 속도로 검게 + 글귀 `END_FX` — 깨어 있음 0.15초 "툭… (라디오 음악)" · 잠 1.6초 "조용히" · 쓰러짐 2.2초 "흐려지며" · 죽음 0.15초 "소리만") → 1 시계 "🕰 05:59 → 06:00" (1.6초 · WK1) → `finish_end_fx` → 엔딩 없으면 요약·[다음 날 ▶] (지금과 같음)
- 엔딩(ED5): `_ending_queue` = `end_radio` → `ending.csv`의 `cutscene` → 컷신마다 `sim.cut`(끝난 하루의 sim 그대로 → CH9 기억 갈래) → 크레디트 창(— 끝 — · 엔딩 이름 · "크레디트 (임시 — 이름은 나중에)") · [이어서 놀기 ▶] = `next_day`(보통 하루 끝처럼 다음 루프 06:00 · ED6) · [처음부터] = `SaveStore.open_profiles` → 타이틀 프로필 화면 · 본 엔딩은 `finish_day`가 이미 `endings_seen`에 넣고 하루 끝 저장
- 타이틀 [엔딩 목록]: `SaveStore.endings_seen_all()`(세 프로필 합침)이 비지 않을 때만 · 본 것 "✓ 이름"(이름 칸이 비면 id) · 못 본 것 "？？？"
- 확인용 인자 `--day-end` (지금 상태로 하루 끝 연출) · `--ending` (good_end 조건으로 엔딩 아침) · `--credits` (크레디트까지) · 타이틀 `--endings`
- 시험: `test_play` +2 → 41 (이유별 끝 연출 셋 + 시계 → 요약 · 엔딩 흐름 end_radio → end_good → 크레디트 → 루프 2) · `test_save` +1 → 20 (엔딩 목록 합침) · 끈 복사본(`passed_out` · end_radio 차례) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0
- `true_end` 이름 칸이 비어 있음 → 목록에 id `true_end`로 보임 (CSV 그대로 · 이름은 ② 때)

**G6f-2 기록** (2026-12-19)
- `Settings`(`scripts/core/settings.gd`, 정적) — `user://settings.cfg`(프로필과 따로 · 기기 단위) · `ensure()`를 타이틀·플레이·3D 시작 때 · 값: 음량 `master`·`music`·`sfx`(0~100 → 오디오 버스 Master·Music·SFX, 없으면 만듦 · 0이면 음소거) · `fullscreen` · `text`(작게 0.9·보통 1.0·크게 1.15 = 창 `content_scale_factor`로 화면 전체 배율)
- 입력 동작 14개(`Settings.ACTIONS`): interact E · list R · bag I · bookmarks B · journal J · stats K · menu Esc · attack F · guard G · dodge Space · move_up·down·left·right WASD(+방향키) — 코드에서 키 번호 대신 `is_action_pressed` · 키 바꾸기는 첫 키만, 다른 동작의 첫 키면 서로 맞바꿈(`set_key`) · 둘째 키(방향키)가 다른 동작의 첫 키가 되면 뺌 · 버튼·안내 글자는 `Settings.key_name`으로 지금 키
- `SettingsPanel`(`scripts/ui/settings_panel.gd`) — 타이틀 [설정]과 메뉴 [⚙ 설정] 탭이 같이 씀 · 키 버튼 → "키를 누르세요…" → 다음 키(다시 누르면 취소) · 맞바꾸면 안내 줄 · [기본값으로]
- 일시정지 메뉴: 상단 [🎒 소지품]·[📖 책갈피]·[📔 일지]·[📊 스탯]·[☰ 메뉴] (글자에 지금 키) · 지금 창들이 탭 — 창 위에 탭 줄(`MenuBar`), 아래에 [계속하기 Esc]·[타이틀로](저장 뒤)·[끝내기](저장 뒤) · [Esc] = 열기(마지막 탭)·닫기 · I·B·J·K = 그 탭 열기, 같은 탭이면 닫기 · 보관함·교환·스스로 죽음 창은 탭이 아님(탭 줄 없음 · [Esc]로 닫힘 · 그동안 탭 키는 안 먹음) · 대화·컷신·하루 끝 중에는 안 열림 · 떠 있는 동안 시간 멈춤(창 규칙 그대로)
- 확인용 인자 `--menu 탭` · 타이틀 `--settings`
- 시험: `test_play` +2 → 43 (메뉴 — Esc·탭 줄·단축키·계속하기·시간 멈춤·보관함 창 / 설정 — 키 바꾸기 뒤 새 키로 동작·맞바꿈·상단 글자·파일 저장·다시 읽기·음량 → 버스·기본값 · 시험은 `user://test_settings.cfg`) · 끈 복사본(맞바꿈 · 책갈피 탭 줄) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0 · 글자 크기 "크게" 화면으로 확인

**G6f-3 기록** (2026-12-19)
- `Play3D.press_r`: 원형 메뉴가 떠 있으면 닫기 → 목록 창이 닫혀 있고 가까운 대상이 있으면 `open_radial` → 아니면 목록 창(대상 없는 행동·기다리기·잠·스스로 죽음 ⭐11)
- 대상 `radial_subject` = 사람 > 바닥 아이템 > 보관함 (`rep_action`과 같은 순서 · 같은 거리 규칙) · 고를 것 `radial_options`:
  - 사람: 💬 말 걸기(`prio_talk`) · 💰 거래(`prio_trade`) · 🕶 훔치기(`prio_steal`) — NPC만 · 👂 엿듣기 🟢🔴(순위 1) · 👊 주먹·✋ 밀치기(순위 0)
  - 바닥 아이템: ✋ 줍기(`prio_pickup`) / 보관함: 🗄·🔒 열기(`prio_pickup`)
  - 그 대상을 `target`으로 하는 상호작용 행동 (`player_action.priority`) — 집중 모드면 거래·훔치기·엿듣기·타격 없음 (텍스트 사람 줄과 같음) · 전투 중이면 행동 없음
  - 순위 높은 것부터, 같으면 넣은 순서
- 회색: 필이 바쁨(`phil_block`·걷는 중)·싸우는 중 → 누르면 "(이름 — 이유)" · 행동의 `locked` → "🔒 이름" · 누르면 `phil_act`가 그 혼잣말 bark (시간 안 씀 · 5.1)
- 그림: 3D 칸 가운데(가로 0.67)에 대상 이름 + 버튼을 원 위에 (반지름 120 + 4개 넘으면 늘어남) · 아래 안내 줄 · 숫자 키 1~9 · [R]·[Esc] 닫기 — `_input`이 먼저 받아 메뉴 창이 열리지 않음 · 떠 있는 동안 `play.radial_open` → 시간 멈춤·이동 잠금 · 고르면 닫고 실행
- 안내: 대표 행동이 말 걸기·줍기·열기이고 더 있으면 `[E] 라디오에게 말 걸기 · [R] +1` (대상·분이 바뀔 때만 다시 셈)
- 확인용 인자 `--radial` (라디오 곁에서 엶)
- 시험: `test_play3d` +4 → 35 (라디오 곁 원형 메뉴·순위·시간 멈춤·이동 잠금·안내 +1 / [Esc] 닫힘·숫자 2 → 라디오 끄기 / 회색 칭찬하기 → 혼잣말 bk001_speech_low · 시간 안 씀 / 대상 없으면 목록 창) · 끈 복사본(원형 메뉴 시간 멈춤 · [Esc] 먼저 받기) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0

**G6g 기록** (2026-12-19 · 사용자 "G6g 진행해줘")
- `RailBot.new("chaos", inject, 시드)` — 집중 모드는 idle처럼 허용 버튼을 누름 · inject(RL14-4 형식, `rail_test.csv`는 여전히 만들지 않고 `test_rail.gd`의 `CHAOS_CASES`에): `kill@HH:MM`(추락사 `fall_death` → died) · `end@HH:MM`(고를 수 있는 첫 스스로 죽음) · `save@`·`load@`(책갈피 — run_day 처리기) · `absent:인물`(매분 `shown = false` — 곁·말 걸기·gate에서 빠짐) · `release`(출시판 RL13 `skip_stuck`)
- 아무 입력(시드 ≥ 0): 4분에 한 번쯤 걷기·말 걸기·상호작용·타격·줍기·사용·기다리기·잠(20시 뒤) 중 하나 · 싸우는 중이면 그 분의 합 1~4개를 아무 선택으로 · 대화 선택지도 시드로 · 난수는 **(시드, 분)으로 분마다 다시 정함** → 같은 시드 = 같은 하루 · 되감기 재현도 같은 입력
- 시험 목록 9개: kill(단계 1) · absent:rita(단계 1) · absent:rita + release · 레일 중 아무 입력(단계 1·3) · 자유 아무 입력(시드 1~3) · 자유 save@09:00·load@13:00(시드 4) — 결과는 `tools/verify/report/rail_bot.md` 끝 "chaos 봇" 표(입력 종류별 시도/됨)
- 확인 (`test_rail` +9 → 61): kill → died · 단계 그대로(RL3) / absent·레일 중 아무 입력·자유 아무 입력 → 실행 오류·시간 멈춤 0 · 하루 끝까지 / 출시판이면 리타 없이도 17/17구간(막힘 6) → 단계 2 / 같은 시드 = 같은 하루 / 되감기 재현이 아무 입력에서도 맞음
- **고친 시험 버그**: `_bot_day`가 되감기 알림을 `(ctx["notes"] as PackedStringArray).append_array(...)`로 복사본에 덧붙여 늘 비어 있었음 → G6a부터 "책갈피 재현이 맞음"(단계 5·6)이 실제로는 확인되지 않았음. 고친 뒤에도 단계 5·6 재현은 맞음(통과)
- 끈 복사본(난수를 분마다 다시 정하지 않음 → BM3 알림으로 실패 · release 무시) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0

**G6h 기록** (2026-12-19 · 사용자 "디버그용 단계·시각 골라 바로 이동을 만들어줘")
- `RailBot.fast_forward(sim, until)` (정적) — 순간 이동이 아니라 06:00부터 실제로 돌림 → 그 시각의 루틴·레일·아이템 상태가 진짜 하루와 같음(결정적) · 필 역할 = `sim.phil_bot`(없으면 가만히) · 대화는 자동(`talk_choose`, 없으면 첫 선택지) · 컷신 넘김 · 책갈피 저장은 그 자리, 불러오기는 무시 · 돌려줌 "" = 도착 / "하루가 끝남 (…)" · "시간이 멈춤 — …"
- 디버그 화면(`debug_sim`) 둘째 줄: [처음부터] 옆에 시각 칸(HH:MM) + [⏩ 바로 이동] — 고른 루프·레일 단계·필 모드(가만히·따름·레일 + idle/ideal 봇)로 처음부터 → 그 시각까지 · 기록에 "⏩ 바로 이동 — 단계 · 시각 · 레일" 한 줄 · 확인용 인자 `--jump 단계 HH:MM` (레일 + idle 봇)
- 레일 줄 둘째 줄: `gate 인물@장소(노드)` · "막힘까지 N분"(deadline + rail_stuck_min − 지금 · deadline 없는 구간은 안 보임) · "⚠ 막힘 N건 (마지막 HH:MM)" — `RailRunner.gate_now()`·`stuck_in()`
- 플레이 화면에서 그 시각부터 직접 해 보려면 지금처럼 `-- --skip-opening --stage N --to HH:MM` (화면 버튼은 만들지 않음 — 개발판 디버그는 디버그 화면에)
- 시험 `test_rail` +4 → 65 (단계 1 · 09:00 = idle 하루 통째 기록의 그 시각 구간 · 같은 이동 = 같은 세상 요약 · 막힘까지 분 / gate 있는 구간으로 이동하면 gate 인물 표시 / 단계 4 · 20:00 도착 / 하루 끝을 넘으면 멈춘 이유) · 끈 복사본(막힘까지 분) 실패 · 16종 모두 통과 · 하루 비교 117/0

**G6i 기록** (2026-12-19 · 사용자 "추천대로 진행해줘" — 제안: 패널 분리 · 별도 OS 창 · F12 · 봇 조종 · 바로 이동 · 디버그 세션 저장 끔 · 디버그 빌드만)
- `DebugView`(`scripts/debug/debug_view.gd`) — 상태 줄·레일 줄(gate·막힘까지)·NPC 표·기록을 debug_sim에서 떼어 냄 · `attach(sim)`으로 볼 세상을 붙임 · debug_sim은 자기 세상을 붙여 예전과 같음
- `GameDebugPanel`(`scripts/debug/game_debug_panel.gd`) — 머리 줄(시각·루프·봇·디버그 세션) · 속도 ⏸·×1·×4·×20·×100 · 🤖 봇 칸(끔·idle·ideal·wander·chaos) + 시드 · ⏩ 단계·시각 [바로 이동]·[지금 단계로] · DebugView · `play.sim`이 바뀌면(되감기·바로 이동·다음 날) 스스로 다시 붙음 · 분·기록이 바뀔 때만 표를 다시 그림
- PlayText: [F12](`OS.is_debug_build()` · 키 바꾸기 대상 아님) → `toggle_debug` · 창 = `Window`(`force_native` — 맥에서 진짜 두 번째 창) · 닫으면 자리를 `Settings.values.debug_rect`에 · 화면 없는 시험은 창 없이 패널만
- 봇 조종 `set_debug_bot(kind, 시드)`: `sim.phil_bot`·`talk_choose`에 봇 · 새 하루(`_start_day`)·되감기(`Bookmarks.rewind`에 봇 넘김)에도 다시 붙음 · 필 입력 잠금(텍스트 행동 줄 숨김 · 3D 이동·[E]·[R] 막음) · 대화·컷신 창은 0.6초 보여 준 뒤 `panel.close()` → 봇의 선택으로 · 텍스트 전투 대기 없음 · 집중 모드 책갈피(단계 5·6)는 1번 칸 저장 → 불러오기(3번까지) · 상태 줄 "🤖 봇 조종 (ideal)"
- 디버그 세션 `_enter_debug`: 봇을 켜거나 바로 이동하면 `profile = -1` → 그 세션은 자동 저장·책갈피 기록 안 함 (봇 입력은 재실행 기록에 없어 이어하기가 어긋나므로 · 타이틀에서 이어하면 마지막 정상 저장부터) · 기록 "🛠 디버그 세션"
- 바로 이동 `debug_jump(단계, 시각)`: 창·메뉴를 닫고 새 GameState(단계) → `_start_day` → `RailBot.fast_forward` → 지나간 기록은 화면 기록에 쏟지 않음 → `rewound`로 3D를 다시 세움
- 확인용 인자 `--debug`(창 열기) · `--debug-bot 종류` · `--debug-embed`(게임 창 안에 그려 찍기용)
- 시험: `test_play` +3 → 46 (같은 세상 표 · ideal 봇 → 입력 잠금·저장 안 함·창 자동 넘김·09:30까지 레일 9구간 / 바로 이동 단계 4 · 20:00을 창이 따라감·봇 그대로 / 봇 끔) · `test_play3d` +1 → 36 (봇 조종 중 이동·[R] 잠금 · 3D 필이 봇 이동을 따라감 72m) · 끈 복사본(새 세상 다시 붙기 · 새 하루에 봇 다시 붙기) 각각 실패 · 16종 모두 통과 · 하루 비교 117/0 · 게임 창 안에 그려 찍어 확인 (진짜 별도 창은 이 환경에 화면 찍기 권한이 없어 못 찍음)

- **고침 (사용자 화면으로 발견, 2026-12-19)**: 디버그 창이 게임 창 안에 그려지고 오른쪽 아래가 잘림 → 원인 ① `Window.new()`는 처음부터 보이는 상태라 `force_native`를 바꾸지 못함("Can't change force_native while a window is displayed") — 숨긴 채 정하고 `add_child` 뒤 `show()` ② 별도 창을 못 만드는 실행(편집기 Game 탭 임베드 — Godot 4.4+ 기본)이면 `FEATURE_SUBWINDOWS`가 없음 → 게임 창 안 오른쪽에 맞춰 띄우고 창 머리에 이유·방법(Game Embed Mode = Disabled 또는 터미널 실행) 안내 · 별도 창일 때만 자리 기억 · 열 때 "디버그 창: 별도 OS 창 / 게임 창 안 (화면 서버 …)"를 출력 · 터미널 실행에서 별도 OS 창 확인(출력)

**고침 1 기록 — 화면 배치** (2026-12-19 · 사용자 화면: 상단 정보가 늘자 왼쪽 정보 칸도 함께 늘어나 기록이 3D 위로 삐져나옴 · 사용자 결정 "글자는 모두 보여야" → 넘치면 자르지 않고 아래로 줄바꿈)
- 원인: 상단 줄(시계·루프·버튼 9개)이 정보 칸 안의 한 줄 HBox — 줄바꿈이 없어 최소 폭이 칸 폭을 밀어냄 (배경만 34%에 남고 내용·스크롤 막대는 늘어남) · 루프 글자에 상태(⏸ 목록·🤖 봇·🛠 디버그)를 이어 붙여 더 길어짐
- 상단 줄 `_top`(HFlowContainer) — PlayText 바로 아래 화면 전체 폭 · 3D는 반투명 배경 `_top_bg` · 시계·루프 · 상태 배지 셋(`_set_badge` list·bot·debug — 글자 그대로) · 버튼은 오른쪽(빈 칸이 밀어 줌) · 넘치면 둘째 줄 → `top_h`가 늘고 정보 칸이 그 아래에서 시작
- `_layout()` — 상단 줄 크기·화면 크기가 바뀔 때마다: 정보 칸 위 = `top_h` · 3D 정보 칸 폭 `panel_w` = 화면 폭 × 0.34를 400~520px로 · 정보 칸 `clip_contents` · 신호 `layout_changed` → 3D [R] 안내·원형 메뉴를 `view_center()`(정보 칸 오른쪽 · 상단 줄 아래의 가운데)로
- 줄바꿈: 정보 칸 글자 줄 모두 autowrap(상태 줄 추가) · 정보 칸 버튼(`_moves`·`_people`·`_acts`·`_things`)은 `_fit_button` — 글자가 칸보다 길면 버튼 안에서 줄바꿈(폭 = 칸 안쪽) · 🎯 표시가 붙을 때·폭이 바뀔 때 다시 맞춤
- 지키기: `overflow_items()` = 정보 칸 안쪽 폭을 넘으려는 항목 · 디버그 빌드는 refresh 뒤 출력 창에 한 번씩 경고 ("정보 칸 폭을 넘는 항목 — 줄바꿈을 켤 것")
- 시험: `test_play3d` +4 → 40 (배지 셋 켜도 폭 435·상단 줄 아래·넘침 0·기록 칸 안 / 긴 버튼 줄바꿈 폭 403·높이 55 / [R] 안내·원형 메뉴 3D 영역 가운데 / 좁은 화면(배율 1.6) 상단 줄 두 줄 59→95·폭 최소 400·넘침 0) · `test_play` +1 → 47 (텍스트 모드 상단 줄 분리·넘침 0) · 버튼 줄바꿈을 끈 복사본에서 시험 실패 · 1280×720 · 좁은 화면 찍어 확인
- 시험이 보던 `_loop_label` 상태 글자 → `badge_text()`

**고침 2 기록 — 3D 표시** (2026-12-19 · 사용자 "추천대로 진행해줘" — 정할 점은 추천안으로 정함)
- 원형 메뉴 `radial_center()`: 대상이 선 자리(`radial_anchor_world` — 사람·바닥 아이템 노드 · 보관함 spot · 차 밖이면 필)를 화면에 비춘 곳이 가운데 · 버튼이 3D 영역(정보 칸 오른쪽·상단 줄 아래·화면 안) 밖으로 나가면 안으로 밀어 넣음 · 대상 이름은 둥근 메뉴 위 (가운데는 대상이 보이게) · 버튼 `_solid_button` 불투명 배경·테두리 (전: 3D 칸 가운데 · 반투명)
- 같은 자리 사람: 간격 `STACK_GAP` 0.7 → 1.2m · `_stack(node, n)` — n번째 사람의 이름표·체력 바 +0.35m, 말풍선 +0.8m씩 (최대 3) · 걷는 사람은 0으로
- 엿듣기 말풍선 기록 머리 글자 🗨 → 👂 (글꼴에서 어두운 덩어리로 보였음 · 사람 줄 [👂 엿듣기]와 같은 기호)
- 경고 "Nodes with non-equal opposite anchors…": play_3d가 앵커를 화면 전체로 둔 PlayText에 `size`를 직접 넣던 것 (CanvasLayer 아래라 필요하다고 봤던 것) → 없앰 · 앵커·오프셋만으로 화면에 맞음
- 시험: `test_play3d` +3 → 43 (크기 직접 지정 없이 화면에 맞음 / 원형 메뉴 대상 둘레·3D 영역 안·불투명 / 같은 자리 두 사람 간격 1.20m·이름표 2.10/2.45·말풍선 3.00/3.80) · 끈 복사본 실패 · 라디오 원형 메뉴 찍어 확인 · 3D 실행에서 경고 0줄

**G6i 해 보고 나온 것** (한 번에 고칠 때)
- ✅ ~~3D 화면을 열 때마다 "Nodes with non-equal opposite anchors…" 경고 한 줄~~ → 고침 2
- debug_sim 대화 줄에 "💬 필"이 보임 (필 곁 목록에 필 자신 — 전부터)

**G6g 해 보고 나온 것** (한 번에 고칠 때)
- 개발판(`skip_stuck` 꺼짐)은 막힘 경고만 하고 그 구간에 머묾 (RL13 그대로) → 리타가 없으면 단계 1이 meet_rita(07:46)에서, 레일 중 아무 입력이면 단계 1 breakfast·단계 3 return에서 멈춘 채 깨어 있는 채 아침 → 같은 단계를 다시. 레일 중 무엇이 리타를 놓치게 했는지(필이 쓰러짐·싸움 등) 살펴볼 것
- 아무 입력의 `사용`이 늘 실패(0번 됨) — 소지품에 쓸 수 있는 물건이 없을 때의 거절 문구 확인

**G6f 해 보고 나온 것** (G6를 끝낸 뒤 한 번에)
- ✅ ~~원형 메뉴가 3D 칸 가운데에 뜸 (대상 머리 위가 아님) · 버튼 배경이 반투명이라 뒤 이름표와 겹쳐 보임~~ → 고침 2 (대상 둘레 · 불투명)
- 라디오는 06:00 방송 중 말 걸기를 거절 — 원형 메뉴 첫 칸(대표)이 거절되는 말 걸기 (대표 순위를 상황 따라 바꿀지)
- 설정 탭의 음량 막대가 창 끝까지 길게 늘어남 · ⚙ 글자가 작게 보임
- ✅ ~~3D 화면에서 상단 버튼 줄이 왼쪽 텍스트 칸 폭에 갇혀 3D 위에 겹침~~ → 고침 1 (상단 줄 분리)

**G6e 해 보고 나온 것** (G6를 끝낸 뒤 한 번에)
- ✅ ~~3D: 같은 자리에 선 두 사람(수송차 브루스·프랭크)의 이름표·말풍선이 겹침 (자리 나누기 0.7m가 좁음)~~ → 고침 2 (1.2m · 높이 엇갈림)
- ✅ ~~🗨 글자가 글꼴에서 어두운 덩어리로 보임~~ → 고침 2 (👂)

**G6d 해 보고 나온 것** (G6를 끝낸 뒤 한 번에 — 2026-12-19 사용자 결정)
- 체력 바 글자 `█`·`░`의 폭이 글꼴에서 달라 바 길이가 조금 들쭉날쭉함 (텍스트 · 그림 바로 바꿀지)
- 전투 중에도 "놓인 것" 줄(줍기·보관함)이 보임 — 누르면 "싸우는 중"으로 거절 (숨길지)
- 프랭크 공격 60 · 필 방어 15 → 한 합 피해 53 → 가만히 있으면 2합(4초)에 기절 · 텍스트도 방어만 눌러 ~10합 — 밸런스(② 때)
- 사망 연출은 글귀만 (소리·화면 끊김 효과는 G6f 화면 정리 때)

---

## 4. 구현 설계

> 단계마다 채움. 규칙은 system.md 번호로 가리킴.

| 부분 | 파일 | 규칙 | 상태 |
|---|---|---|---|
| 타이틀 (메인 장면) | `scenes/title.tscn` · `scripts/ui/title.gd` — 이어하기·새 게임(프로필 3칸)·끝내기 · 시트 수·해시 표시 | SV2 | G1a → G4b → G6a-1 |
| 데이터 로더 (autoload `Data`) | `scripts/data/data_loader.gd` | 1.1 · 1.3 · 1.5 | G1a |
| 데이터 시험 | `tests/test_data.tscn` · `test_data.gd` | — | G1a |
| 하루 시뮬레이션 | `scripts/core/sim.gd` (`Sim` — autoload 아님, 하루마다 `Sim.new()` · 다 쓰면 `close()`) | 4.4 · TR13 · TR11 | G2a |
| 세계 상태 | `scripts/core/world_state.gd` — 변수·`mem`·문·스탯·관계·열쇠 · 분 시작 기록 | 3.1 · 4.17 · 4.18 · TR13 | G2a |
| 실행 상태 | `scripts/core/actor_state.gd` — 행·단계(FRESH·WAITING·RUNNING·DONE)·위치·실패 정보 | 4.5 · 4.9 | G2a |
| 행동 실행 | `scripts/core/routine_runner.gd` — `action.csv`의 `base_time`·`end` 뜻·`target` 종류로 처리 | 4.7 · 4.8 · 4.11 | G2a |
| 조건식 평가기 | `scripts/core/expr_eval.gd` — `칸_x` 식을 `Expression`으로 · 식 안 이름 = 메서드 | 4.5 | G2a |
| 이동 | `scripts/core/travel.gd` — `place_link` 최단 경로 (시작할 때 계산) | 3.2 TL1~TL3 | G2a |
| 디버그 화면 | `scenes/debug_sim.tscn` · `scripts/debug/debug_sim.gd` — 시계·속도·NPC 표·기록·루프/단계/필 위치 설정 · (G3b) 말 걸기·대화 창 · (G4a) 레일 + 봇 모드·레일 한 줄 | RL14-5 | G2a |
| 시뮬레이션 시험 | `tests/test_sim.tscn` (`-- --dump` = 기록 파일 `user://sim_day.txt` · `sim_lobby.txt`) | — | G2a |
| 트리거 | `scripts/core/trigger_runner.gd` (`TriggerRunner`) — 평가·보류·끊기·`return`·복귀 이동 · 처리 구간 상태는 `ActorState`(`handler`·`handler_prio`·`rp`·`pending`·`cut_row`·`forced_wait`) | 4.12 TR4~TR11 | G2b |
| 트리거 시험 | `tests/test_trigger.tscn` — 가짜 루틴(`ActorState.use_rows` · `Sim.add_actor`)으로 규칙별 | — | G2b |
| 공동 행동 | `scripts/core/group_runner.gd` (`GroupRunner`) — 공동 구간 `groups` · 참여자 위치 맞추기 `sync` · `talk` 자동 모이기 · 이벤트 actor · escort 필 따라가기 | 4.10 · GT · TR12 · ET4·ET6 | G2c |
| 공동 행동 시험 | `tests/test_group.tscn` — 가짜 루틴 여러 명 (주관자 lead · 참여자 p1·p2 · 필 escort·command) | — | G2c |
| 대사 변환 | `tools/convert/dialogues.py` — `ctl` 흐름 풀기 · D10 검사 · `effect_x`·`locked_x` | 7.7 · 7.8 · D10 | G3a |
| 대사 실행기 | `scripts/dialogue/dialogue_runner.gd` (`DialogueRunner`) — 줄·메뉴·끝 · 시간 · 기억·효과·기록 | 7.3~7.8 | G3a |
| 대화 보기 | `scenes/debug_dialogue.tscn` + `scripts/debug/debug_dialogue.gd` — 임시 텍스트 화면 | — | G3a |
| 대사 시험 | `tests/test_dialogue.tscn` — 낸시·바니·행사 대화로 규칙별 + 413개 전체 걸어 보기 (`-- --dump` → `user://dialogue_walk.txt`) | — | G3a |
| 대화 연결 시험 | `tests/test_talk.tscn` — 가짜 루틴 n1·n2 + 가짜 대화(`Data.add_test_dialogue`)로 7.6 규칙별 | — | G3b |
| 하루 검증 | `tools/verify/compare_day.py` — `test_sim -- --dump`의 `arrivals_*`·`visited_*` ↔ 메모 "HH:MM 도착" · 보고서 `tools/verify/report/day.md` | G2 결정 7 | G2c |
| 레일 변환 | `tools/convert/rails.py` — D11·D12 · `effect_x` · `phil_wake_x` · 보고서 `report/rail.md` | 6.6 · D11 · D12 · 4.17 | G4a |
| 레일 실행기 | `scripts/core/rail_runner.gd` (`RailRunner` — `Sim.rail`) | 6.6 RL · FO | G4a |
| 효과 | `scripts/core/effects.gd` (`Effects` — 대사·레일·행동 공용) | 7.8 · 4.18 | G4a |
| 루프 넘기기 | `scripts/core/game_state.gd` (`GameState`) | 6.2 · LE6 · 4.17 | G4a |
| 레일 봇 | `scripts/core/rail_bot.gd` (`RailBot` — `idle`·`ideal`) | RL14-3 | G4a |
| 레일 시험 | `tests/test_rail.tscn` — 가짜 레일(`rail.use_rows`) 규칙별 + 봇 단계 1~6 · 기준표 `tools/verify/report/rail_bot.md` (`-- --dump` → `user://rail_stage{n}.txt`) | RL14 | G4a |
| 텍스트 플레이 | `scenes/play_text.tscn` · `scripts/ui/play_text.gd` (`PlayText`) · 대화·컷신 창 `scripts/ui/talk_panel.gd` (`TalkPanel`) · 이름 `scripts/ui/play_names.gd` | PT · FO · TS · CS | G4b |
| 플레이 화면 시험 | `tests/test_play.tscn` — 화면 버튼으로 단계 1 하루 + 화면 요소 | — | G4b |
| 마을 배치 | `scripts/world/town_layout.gd` (`TownLayout`) — 장소·문·spot·문 앞 spot · `place_at` · 기준점 | W1~W7 · RM10 · RM11 · SP17 | G5a |
| 3D 맵 | `scripts/world/town.gd` (`Town`) — 켤 때 생성 · 벽·문짝·영역·spot · 잠금 · 내비게이션 | RM8 · RM10 · 3.1 | G5a |
| 이동 시간 측정 | `scripts/world/travel_measure.gd` (`TravelMeasure`) → `map/travel_auto.csv` · 보고서 `tools/verify/report/travel.md` | 3.2 TL1·TL7 | G5a |
| 맵 보기 | `scenes/debug_map.tscn` · `scripts/debug/debug_map.gd` | — | G5a |
| 맵 시험 | `tests/test_world.tscn` (`-- --write` = 이동 시간 파일·보고서 쓰기) | D6 | G5a |
| 3D 플레이 | `scenes/play_3d.tscn` · `scripts/ui/play_3d.gd` (`Play3D`) — 필 몸·카메라·경계 `phil_cross`·NPC 보간·[E] · `PlayText` 3D 모드 겹침 | RM10 · TL5 · RL4 · 3.1 | G5b |
| 3D 플레이 시험 | `tests/test_play3d.tscn` — 3D + idle 봇 단계 1 · 직접 걷기 | RL14-3 | G5b |
| 저장 | `scripts/core/save_store.gd` (`SaveStore` — 프로필 파일) · `Sim.replay_log`·`replay()`·`digest()` · `GameState.to_dict`·`from_dict` · `PlayText.save_now`·`load_game` | 6.4 SV | G6a-1 |
| 저장 시험 | `tests/test_save.tscn` — 저장 폴더 `user://test_save/` | SV1~SV7 · BM | G6a-1 → G6a-2 |
| 아이템 | `scripts/core/items.gd` (`Items`) · `Sim.stat`·`phil_pickup`·`phil_drop`·`phil_equip`·`phil_use`·`phil_box_*`·`box_near` · `RoutineRunner._begin_item`·`_finish_item` · `GameState.boxes` | 5.4 · 5.2 CB4 | G6b-1 |
| 아이템 시험 | `tests/test_item.tscn` | 5.4 IN·IA·PI·BX·PB · CB4 · BM5 | G6b-1 |
| 아이템 화면 | `PlayText` 놓인 것·소지품 창(`open_bag`)·보관함 창(`open_box`) · `Play3D.sync_items`·`nearest_item`·`nearest_box` | 5.4 PI2·BX7 · EQ6 | G6b-2 |
| 거래·훔치기 | `scripts/core/trade.gd` (`Trade`) — 상점·거래·선물·훔치기·목격자·내장 반응·성장 한도 · `Sim.trade_open`·`phil_trade`·`phil_steal`·`phil_negotiate` | 5.4 XC·TD·SH·ST·BX9 · 5.5 WT · 5.2 GR | G6c-1 |
| 거래 시험 | `tests/test_trade.tscn` | 위 + 실제 돈가방 털기 | G6c-1 |
| 전투·죽음 | `scripts/core/combat.gd` (`Combat`) — 타격·맞은 반응 내장 행·합 단위 전투·기절 · `Sim.phil_strike`·`phil_combat`·`phil_end`·`end_reason` | 5.2 CB1~CB10 · PA4~PA8 · 6.1 LE3·SD | G6d-1 |
| 전투 시험 | `tests/test_combat.tscn` | 위 | G6d-1 |
| 엿듣기 | `scripts/core/overhear.gd` (`Overhear`) — 말풍선 시간표·들음·그래픽 노블(들키기·읽은 만큼 시간·끼어들기) · `Sim.phil_overhear`·`phil_overhear_done`·`journal_add` | 7.2·7.4 OH · DC7·DC8 · JN11~13 | G6e-1 |
| 엿듣기 시험 | `tests/test_overhear.tscn` | 위 | G6e-1 |
| 일지 | `Sim.journal_add`·`journal_sorted`·`_journal_watch`·`rewind_to`(JN15) · `RoutineRunner._journal_node` · `GameState.journal` · 화면 일지·스탯 창 | 4.13 JN1~JN15 · PA8 · SD7 · GR4 | G6e-3 |
| 일지 시험 | `tests/test_journal.tscn` | 위 | G6e-3 |
| 교환 화면 | `PlayText` 사람 [💰 거래]·[🕶 훔치기] · `open_trade`·`open_steal` · `_render_trade`·`_render_steal`·`_gauge`·`_witness_line` | 5.4 XC·SH9·ST5 · 5.5 WT6 | G6c-2 |
| 책갈피 | `scripts/core/bookmarks.gd` (`Bookmarks` — make·label·usable·rewind) · `Sim.bookmark_save`·`rewind_to`·`talk_restore`·`begin_day` · `RailRunner.start_after_rewind` · `PlayText` 책갈피 창·되감기 연출 | 6.4 BM · WK1 | G6a-2 |

**1분 처리** (`Sim.step`) — 예약된 세계 변화 → 분 시작 기록 → 트리거(TR5~TR10) → 강제 시작(TR11) → 노드 실행(이벤트 → NPC, `sheet_num` 순) → 만남 기록 → 다음 분
- 식은 분 시작 기록을 읽음 — 자기 상태·자기가 이번 분에 쓴 값만 바로 보임 (TR13-1·TR13-2)
- 같은 분에 다른 사람이 같은 값을 다르게 씀 → 나중 것이 남고 경고 (TR13-3)
- 판정 순서 4.8: `cond`(→ `else`) → FT1~FT4 → `start` 대기 → FA → 실행 → `next`/`fail` · `clears_fail` 행동은 성공 때 실패 정보를 지움
- `.node` = 위로 가장 가까운 **시트에 쓴** label (묶음 안 자동 label `go_home#1.sleep` 등은 건너뜀)

**`Data` 조회 함수** (사전 기반 — 시트별 클래스는 ② CSV 구조 확정 뒤)
| 함수 | 돌려주는 것 |
|---|---|
| `sheet(name) -> Array[Dictionary]` · `sheet_info(name)` · `sheet_names()` | 시트의 행들 · JSON 전체 · 시트 목록 |
| `row(sheet, id) -> Dictionary` · `has_id(id)` | id로 행 하나 (없으면 빈 사전) · 전역 id 표(1.3)에 있는지 |
| `dialogue(id) -> Array[Dictionary]` · `has_dialogue(id)` | 대화 한 편의 행들 |
| `label_row(sheet, label) -> int` | 루틴 label의 행 번호 (없으면 -1 · 묶음 안 label은 `묶음#n.label`) |
| `cfg_int` · `cfg_float` · `cfg_bool` · `cfg_time(name)` | config 값 (`cfg_time`은 분) |
| `data_hash` · `load_errors` | 데이터 해시(세이브 무효 판단) · 읽기 문제 목록 |

- JSON 숫자는 Godot에서 모두 float로 읽힘 → 로더가 `columns`의 `int`·`time`·`ref:label` 열과 트리거 `row`·`labels`를 int로 되돌림 (config `value`는 그 행의 `type`)

---

## 5. 변환 스크립트

- 실행: `python3 tools/convert/convert.py` (`--src`·`--out` 폴더 · `--check` 검사만 · `--verbose` 경고 모두 출력)
- 결과: **오류** → `game/data/`를 바꾸지 않고 `시트:줄 열 — 내용` 출력, 종료 코드 1 / **경고** → 10개 넘으면 개수만 출력 / 목록은 `tools/convert/report/convert.md` (커밋 안 함)

**처리 순서**
1. 읽기: 1행 키 · 2행 타입 · 3행 설명 건너뜀 · `#` 주석 행·메모만 있는 행 빼기 · 열 수가 헤더와 다르면 오류
2. 시트 종류 (ET1-2): 이름 그대로인 표 22장 / `npc_`·`event_` + `nnn` 루틴 / `…_trg` 트리거 / `dlg_` 대사
3. 값 변환 (아래 표) — 빈 칸·`_` 메모 열은 키를 뺌
4. 검사 D1
5. 루틴 처리 (`routines.py`): 묶음 펼치기 → label 해석·빈 칸 채우기·처리 구간 흐름 검사 → 트리거
6. 식 이름 검사 (`exprs.py`) · 아무도 가리키지 않는 label 경고
7. 출력 (시트마다 JSON 하나 + `_manifest.json` · 작성용 `tpl` 제외)

**루틴 처리** (system 4.6·4.8·4.12·4.16)
- 묶음: `tpl` 행 → 본문으로 바꿈. `{x}`는 `param` 값, `{self.x}`는 주인(`character`·`event`의 `sheet_num` 행) 값 → 칸 타입대로 다시 변환·`ref:` 검사. `tpl` 행의 `label`·`cond`·`start`는 펼친 첫 행에 (TP4, 첫 행에 같은 칸이 있으면 오류). 묶음 안 label → `묶음#n.label` (TP5). `_after` → 묶음 마지막 행의 다음 행 (TP9, 루틴을 다 펼친 뒤 계산 → 묶음 안 묶음도 맞음)
- 펼친 행에는 `_tpl`(예: `go_home#2`)·`_tpl_line`(tpl.csv 줄)이 붙음 — 오류 위치 `npc_004:36(go_home#2 tpl:9)`
- 빈 `next`·`else`·`fail` → 다음 행 번호, 마지막 행 → -1 (루틴 끝)
- **TR2-3 흘러듦**: 다음 행이 `on_` label인데 빈 `next`(조건이 있으면 빈 `else`도)로 넘어감 → 오류 / 실패할 수 있는 행동(`action.csv` `fail_pre`·`fail_run` · `start` · `duration`+`end`)의 빈 `fail`만 → 경고
- **처리 구간의 범위** = `on_` label에서 `next`·`else`·`fail`을 따라 실제로 갈 수 있는 행 (본 루틴 영역으로 나가면 끝) → `goto on_공통몸통`의 `return`도 셈 (TR2-5·`end` 경고)
- 아무도 가리키지 않는 label 경고: `next`·`else`·`fail` · 트리거 · 식 안의 이름(`x.node == label`) · `rail.csv` `gate`에 없는 label (묶음 안 label 제외)

**식 이름 검사** (4.5 · 4.18) — 식 칸의 모든 모양(조건식 · 효과 `a = b / c = d` · 보정 `attack +15` · `조건 ? 값` · `~10`)에서 **이름만** 봄 (문법은 G2 평가기)
- 괄호 짝 · 쓸 수 없는 글자 · 없는 함수
- `mem.x` = 범위 `mem` 변수 (그날 변수에 `mem.` → 오류) / 그냥 이름이 `mem` 변수면 "`mem.` 빠짐" 오류
- `end.x` = `reason`·`time`·`sleep`·`ending`·스탯 / `id.x`·`self.x`·`target.x` = 상태값·스탯
- 그냥 이름 = 그날 변수 · 전역 id·spot·엔딩 id · 대화 id · 루틴 label · 행동(`action`·`player_action`·내장) · enum 값(모든 시트 2행 · 실패 코드 · `end.reason` 값 · 대사 `->fail:코드`) · 스탯 · `time`·`loop`·`self`·`target`·`true`·`false`
- 칸 전용: `stat.csv` `phil_wake`의 `reset` / `chose()`·`ever_chose()`의 선택지 이름은 G3에서

| 타입 | JSON |
|---|---|
| `int`·`float`·`bool` | 숫자 · `true`/`false` |
| `time` | 분 (`06:03` → 363 · `25:30` → 1530) · `!07:00` → `"start": 420, "start_force": true` |
| `list:` | 배열 |
| `enum:` · `ref:` · `string` | 문자열 (enum·ref는 검사) |
| `expr` | 식 안의 시각만 분으로 (`time < 08:50` → `time < 530`) · 최종 모양은 G2 평가기 때 |
| config `value` | 그 행의 `type`을 따름 (`day_end` 30:00 → 1800) |

**JSON 모양** — 모든 시트가 "행 배열 + 찾아보기표" (행 하나 = 한 줄 → diff가 행 단위)
```
{ "sheet": "dlg_009", "kind": "dialogue",
  "columns": { "dlg": "string", … },              ← 2행 타입 (로더가 숫자 형 되돌리기에 씀)
  "dialogues": { "tk009_prep": [0, 5], … },        ← 묶음 시트만: 대화·레일·컷신 id → [첫 행, 끝 행 다음]
  "rows": [ {"_line": 4, "dlg": "tk009_prep", "speaker": "lucy", "text": "…"}, … ] }
```
- `kind`: `table` · `routine` · `trigger` · `dialogue` · `rail` · `cutscene` / `_line` = 원본 CSV 줄 번호 (오류 추적, system 1.1)
- 찾아보기표: 대사 `dialogues` · `rail.csv` `rails` · `cutscene.csv` `cutscenes` · (G1b) 루틴 `labels`
- `_manifest.json`: 원본 폴더 · `data_hash`(출력 전체 + 배치의 SHA-256 앞 16자리) · 시트별 종류·행 수 · `layout` — 시각을 넣지 않아 같은 CSV면 같은 결과
- `_layout.json` (G5a): `map/layout.json` 그대로 복사 — 게임이 켤 때 3D 맵을 만듦

**구현한 검사** (부록 D)
| 묶음 | 구현 | 남은 것 |
|---|---|---|
| D1 | ✅ 전체 — 타입·enum · id 형식·중복 · `sheet_num` 중복·999 · 전역 id 중복 · `ref:`(label 제외) · 시트 접두사 · ET1-3 짝 · TR1-3 · 대화 id 중복 · `cfg.` 정의·`set`·미사용(게임 코드의 `cfg_int("…")` 등도 쓴 것으로 셈) | `ref:label`은 G1b |
| D2 | 첫 줄 (exprs.py) · G2b `checks.py`: 예약어(행동·함수·상태값·식 낱말·enum 값)를 id·변수·label·트리거 id로 · 변수 이름 `.`·id와 같음 · 상태값 대상(필 `.node`·NPC `.active`·이벤트 `.talking`) · 실패 코드 · `set`(타입·`mem`·남의 스탯·관계) · 스탯 이름 · `phil_cap`·`phil_wake reset`·`~N` 그룹 | `target ==` 종류 · `phil_wake` 없는 `end.` 값(exprs가 일부) |
| D3 | `label` 3줄 · G2b `checks.py`: 0분 고리 · `target`·`param` 종류 · 금지 시간 칸 · `time_required` · `talk`·`overhear` required · NC4·JN6 · `stay` 동작 · `user`·`actor`(ET4) · gather 대상(ET4-5) · 화자(ET4-6) · 이벤트 잠금(ET6-3) · G2c: GT5 짝 `join` · GD4 열리지 않은 `release` | — |
| D4 | ✅ 전체 | — |
| D5 | ✅ 전체 (`user`는 G2b D3) | — |
| D10 | G3a `dialogues.py`: 구조·참조 오류 전체 · DC9·CH4 경고 · (더함) `chose()` 이름 · 효과 모양 | DC3·DC4 퍼센트·말풍선 · DE4 미리보기 · `--` 빠짐 의심·`->` 남용·행 순서 · `voice` 대본 보고 → G6·③ |
| D11 | G4a `rails.py`: 구조·참조·값 모양 (3장 G4a) · 레일 안 label 중복 | 루틴 시각·NPC 위치 대조(RL11·RL12-5)는 봇 시험 `test_rail` |
| D12 | G4a `rails.py`: 구조 (첫 줄 `speaker` · `?` 닫힘 · 그림 id · 쓰는 곳) | 그림 파일 있는지 → G6 |
| D6 | G5a `test_world`(Godot): Marker3D = 배치 spot · `spot.csv`·`entry`·`i_entry`가 맵에 있음 · `i_` = ItemSpots · 문 앞 spot 겹침·spot 이름과 겹침 · 연결마다 경로 · 배치에 없는 장소(SC3) | `fixed`·`auto` 차이 경고 · `auto` 변화 보고 · `travel_auto.csv` → `auto` 갱신(TL6) → ② · KY6 · RM8 lock 대상 |
| D7~D9 | — | 3장 단계별 (G6~ D8·D9) |

**조건식 다시 쓰기** (G2a · A안) — 조건 칸(`cond`·`start`·`cancel`·`goal`·`unlock_cond` 중 `expr`)마다 `칸_x`를 더함. 원래 식은 오류 메시지용으로 그대로
| 원래 | `칸_x` |
|---|---|
| `x.place == p` / `!=` | `at("x", "p")` / `!at(…)` (이동 중이면 출발지·도착지 모두 참) |
| `x.속성` · `self.속성` · `target.속성` | `v("x", "속성")` · `v(me, …)` · `v(tgt, …)` |
| `mem.x` · `cfg.x` · `end.x` · 그날 변수 `x` | `mem("x")` · `cfg("x")` · `endv("x")` · `day("x")` |
| `time` · `loop` · `self` · `target` · `TRUE`/`FALSE` | `time` · `loop` · `me` · `tgt` · `true`/`false` |
| 그 밖의 이름 (id·label·enum 값·행동·대화 id·스탯·선택지) | 문자열 `"x"` |
| 함수 `near(a, b)` 등 | 그대로 (평가기 메서드) |
- 효과 칸(`a = b / c += 3`)·회색 조건(`? bark`)·보정(`attack +15`)·`~10`은 그 칸을 쓰는 단계에서 나눔

- 작성용 예외: 행동 `tpl`은 `action.csv`에 없어도 됨 (TP7) · `tpl.csv`의 `{x}` 칸은 펼친 뒤 검사 (G1b) · `cutscene` `speaker`의 `narr` (CS7)

---

## 6. CSV 구조 변경 기록

> 진행 중 CSV 형식(시트·열·값 모양)을 바꾸면 여기에 쌓는다 → ② 구조 확정 근거. 값만 고친 것(대사·시각)은 적지 않음

| 날짜 | 시트·칸 | 바꾼 내용 | 이유 | 커밋 |
|---|---|---|---|---|
| 2026-12-19 | `config.csv` | 행 3개 추가 — `fight_minutes` 5 (내장 fight duration) · `ko_wake_health` 10 (기절 뒤 건강) · `npc_knockout_minutes` 30 (NPC 쓰러짐) | G6d ⭐7 — 내장 반응에 쓸 값이 없었음 (임시값) | `c2e40e3` |

---

## 7. 결정 기록

| 날짜 | 결정 | 이유 |
|---|---|---|
| 2026-12-17 | 큰 순서 ① Godot → ② CSV 구조 확정 → ③ 시트 시스템 | Godot 기본 구성을 만들며 CSV가 바뀔 수 있음 → 구조는 거의 굳은 뒤 확정 |
| 2026-12-17 | 원본 `csv_edited/`, ③ 뒤 `csv/` | 지금 최신은 `csv_edited/` |
| 2026-12-17 | git 하나, 게임은 `game/` 폴더 | ① 동안 CSV·변환·코드가 함께 바뀜 → 한 커밋 · 되돌리기 쉬움 · 나중에 `subtree split`으로 나눌 수 있음 |
| 2026-12-17 | GDScript + 타입 명시 (타입 없는 선언 = 오류) | 추가 설치 없음 · `any` 금지 규칙 |
| 2026-12-17 | `game/data/` 커밋 | 받자마자 실행 · 변환 결과 diff |
| 2026-12-17 | 시뮬레이션(G2~G4)을 맵(G5)보다 먼저 | CSV 구조 문제를 먼저 찾음 · 회색 박스 이동 시간은 `build_map.py` 임시값과 크게 다르지 않음 |
| 2026-12-17 | 실행해 볼 수 있는 것: G2 디버그 화면 · G4 텍스트 플레이 · G5 회색 박스 | 그래픽 없이도 G4부터 플레이하며 확인 |
| 2026-12-17 | 메뉴: 화면 목록만 지금 · 게임 바깥 화면은 G4 전에 결정 · 모양은 G5(임시)~G6 | 프로필·저장은 데이터 구조와 이어짐, 모양은 플레이 뒤 |
| 2026-12-17 | 이 문서는 교차 검증 대상 아님 (규칙 번호·경로 참조만 확인) | 진행 기록 |
| 2026-12-18 | G1을 G1a(변환·D1·로더) / G1b(루틴 처리)로 나눔 | 큰 작업을 묶음으로 |
| 2026-12-18 | JSON = 행 배열 + 찾아보기표 한 가지 모양 · 빈 칸은 키를 뺌 | 순서 있는 시트와 표 시트가 같은 모양 · `get(키, 기본값)` |
| 2026-12-18 | 조건식 최종 모양은 G2, 대사 `ctl` 풀기는 G3 | 평가기·대사 실행기를 만들 때 정해야 맞음 |
| 2026-12-18 | 부록 D 검사는 그 검사를 쓰는 단계에서 붙임 | 변환에 꼭 필요한 것부터 |
| 2026-12-18 | 보고서 `tools/convert/report/`는 커밋 안 함 | 매번 바뀌는 생성물 |
| 2026-12-18 | `Data`는 사전 + 타입 있는 조회 함수 · 시트별 클래스는 ② 뒤 | 열이 바뀔 수 있는 동안 고칠 곳 하나 |
| 2026-12-18 | 처리 구간 영역(첫 `on_` 아래)의 일반 label: 본 생활로 돌아가는 줄기는 위로 옮기고, `call` 공통 몸통·죽음처럼 처리 구간에 남아야 하는 것은 `on_` 이름 | TR10 — 영역이 실행 상태(우선순위·복귀 지점)를 정함 |
| 2026-12-18 | TR2-3: 빈 `fail`로만 흘러들 수 있으면 경고 | 실패가 드문 행동까지 오류로 막지 않음 |
| 2026-12-18 | CSV 고친 뒤 `convert.py --check` 오류 0을 작업 규칙으로 (CLAUDE.md) | 이번 오류 14개는 규칙은 있었지만 검사기가 없어 생김 |
| 2026-12-18 | G2를 G2a(핵심·디버그 화면) / G2b(트리거) / G2c(공동 행동·하루 검증)로 | 처음 눈으로 보는 단계를 앞당김 |
| 2026-12-18 | 조건식 = 파이썬이 다시 쓰고 Godot `Expression`이 실행 (A안) · 그날 변수는 `day()` (`var`는 GDScript 예약어) | system 4.5와 맞음 · Godot 코드는 메서드 몇 개 |
| 2026-12-18 | 예약된 세계 변화(봉인 자동 해제 DL1)는 그 분의 시작 상태에 포함 (기록보다 먼저 적용) | 리타·브루스가 18:00 봉인 해제와 같은 분에 움직임 — CSV 메모도 그 전제 |
| 2026-12-18 | `.node`는 묶음 안 자동 label을 건너뜀 | `debbie.node == home`이 `go_home` 묶음 안 `sleep` 행에서도 참 |
| 2026-12-18 | 행동은 이름이 아니라 `action.csv` `base_time`·`end` 뜻·`target` 종류로 처리 | CSV가 바뀌어도 코드가 덜 바뀜 |
| 2026-12-18 | 트리거는 분 시작 기록으로 평가하고 한 명씩 바로 적용 | 2단계 평가에 쓰는 남의 상태는 모두 분 시작 기록 → 평가와 적용을 나눈 것과 결과가 같음 |
| 2026-12-18 | 사용자 결정이 필요한 새 검사는 답을 받을 때까지 경고 `[결정 대기]` (`checks.py` `PENDING`) | `--check` 오류 0 규칙을 지키면서 다음 단계를 진행 |
| 2026-12-18 | `follow`·`seek`는 상대가 걷는 중이면 상대의 목적지로 | 출발지에서 기다리면 따라가는 쪽이 늘 늦음 |
| 2026-12-18 | 복귀하면 끊긴 노드의 끊김 막기(`interruptible`)도 되돌림 | 처리 구간 마지막 노드 값이 남으면 보류 트리거가 막힌 노드를 끊음 |
| 2026-12-18 | 공동 구간 참여자는 자기 이동을 하지 않고 1분 끝에 주관자 위치를 그대로 따름 (`sync`) | 처리 순서(이벤트 → NPC)와 무관하게 같은 결과 · 참여자 열쇠로 막히지 않음 (KY2) |
| 2026-12-18 | 주관자 call 처리 중 + 복귀 이동 중 = 일시 정지 | 복귀 이동 중 따라가면 참여자가 순간 이동함 (시험에서 발견) |
| 2026-12-18 | `escort`·`command` 실패 코드 = `refused` (FA4) | `action.csv` `fail_run` · RL12-4 |
| 2026-12-18 | 하루 검증은 파이썬이 메모와 대조 (Godot은 도착·시작한 행만 기록) | 메모(`_note`)는 JSON에 없음 · 변환기와 같은 줄 번호 |
| 2026-12-18 | `command` 성공 = 필이 출발함 (도착 아님) | 식당→숙소1이 21분인데 마감 10분 — 레일 단계 노드는 "필을 보냄"이 목적 (RL12-4) |
| 2026-12-18 | 대사 흐름 번호는 대화 첫 줄 = 0인 상대 번호 | `Data.dialogue(id)`가 돌려주는 배열을 그대로 따라감 · 조각 시트를 합쳐도 번호가 안 바뀜 |
| 2026-12-18 | 대화 주인 = 대화 id 번호의 인물·이벤트 · 조건식의 `self` · 효과를 쓰는 사람 | 대화 중 얻은 `mem`이 같은 대화의 다음 조건에 바로 보임 (TR13 자기가 쓴 값) |
| 2026-12-18 | `tk` 첫 줄 `speaker`가 비면 시트 주인 (DE3를 `tk`까지) · 선택지 줄은 "위와 같음"을 바꾸지 않음 | 낸시 `tk015_work` 갈래 둘째 줄처럼 말하는 사람을 비운 줄 |
| 2026-12-18 | `->fail`로 끝난 대화도 `talked()` 참 | 대화는 한 것 — 다시 말 걸면 두 번째 인사 |
| 2026-12-18 | 필과의 대화는 그 분의 노드를 모두 처리한 뒤 엶 | 자동 모드(그 자리에서 끝까지)와 화면 모드(여러 프레임) 결과가 같아야 결정성 유지 |
| 2026-12-18 | 대화 시간 동안 필·상대만 묶고 세상은 1분씩 진행 | 7.6 "그만큼 한 번에 경과" — 다른 NPC의 하루는 그대로 흐름 |
| 2026-12-18 | `talk_id`가 있는 `command`·`escort`는 대화 먼저, 행동은 대화가 끝난 뒤 | 단계 노드(RL12-3) "대사 + 강제" 순서 |
| 2026-12-18 | 봇 시험은 Godot headless, 파이썬은 정적 검사만 | 실제 규칙 코드를 두 번 만들지 않음 |
| 2026-12-18 | 필 입력 `phil_*` 하나를 봇·텍스트 화면·(G5) 3D가 함께 씀 · 레일은 입력을 거르는 쪽 | 봇 시험 결과 = 플레이 결과 |
| 2026-12-18 | 집중 모드는 필이 걸음을 마친 뒤 | 이동 중 `goal`이 먼저 참이 되면 허용 행동을 못 해 교착 |
| 2026-12-18 | 길 위에서 멈춘 사람은 그 길과 끝 장소 둘 다에서 곁 (`road`) | 같이 걷다 트리거로 멈춘 NPC가 길 끝으로 옮겨져 필과 엇갈림 (TR4-4) |
| 2026-12-18 | `acted()`·`saw()`는 지금 `witness` = always만 | 은신 판정은 G6 |
| 2026-12-18 | `인물.place = 장소` 효과 = 순간 이동 (도착 기록 포함) | 단계 3 체포 → 유치장 |
| 2026-12-18 | 레일 단계는 06:00에만 · 끝난 레일은 그날 다시 안 켜짐 · hurry 뒤 잠 · `bk001_turn_back` | G4a 결정 4건 (system RL1·RL4·RL5) |
| 2026-12-18 | 메인 장면 = 임시 타이틀 (G1a 메인 장면은 지움) | 실행하면 바로 게임 · 데이터 확인 글씨는 타이틀 아래로 |
| 2026-12-18 | 텍스트 화면 버튼 = `Sim` 필 입력 함수만 · 시험은 화면 하루 = 봇 하루 | 화면이 규칙을 새로 만들지 않게 — 결과가 다르면 화면 버그 |
| 2026-12-18 | 장소 대상 행동은 바로 붙은 장소(문 앞)만 | 지금 있는 방의 문을 두드리는 버튼이 생김 |
| 2026-12-18 | 대화·컷신 창은 하나(`TalkPanel`)를 디버그 화면과 함께 씀 | 같은 코드 두 벌 방지 |
| 2026-12-18 | 3D 맵은 켤 때 `layout.json`에서 바로 생성 (에디터 도구·장면 파일 없음) | 배치를 고치면 변환만 다시 — 생성 장면을 따로 커밋하지 않음 · 0.2초 |
| 2026-12-18 | 벽 = 장소 네 변 − 같은 선 위 모든 문 구간 | 문은 자식 면에만 그려지므로 parent·이웃 쪽 벽도 함께 뚫어야 함 |
| 2026-12-18 | 내비게이션은 문짝을 넣지 않고 굽고, 잠금은 문짝 충돌이 막음 | 잠금은 하루에도 바뀜 — 메쉬를 다시 굽지 않음 · 이동 시간은 모두 열린 것으로 잼 |
| 2026-12-18 | 길 위 장소 나누기는 `build_map.py`와 같은 0.5 m 격자 BFS | W6 이웃 판정과 같은 결과 · 울타리는 입구로만 |
| 2026-12-18 | 이동 시간은 `travel_auto.csv`까지만, `place_link` 반영은 ② (TL6) | 루틴 시각을 맞춘 값 — 넣으면 하루 비교 117 → 114 (G5a 결정 ⭐대로) |
| 2026-12-18 | 3D 필은 직접 걷고 장소 경계를 넘을 때만 `phil_cross` (이동 시간 없이 바로 도착) | TL5 — 필의 장소는 실제 위치로 바뀜 · `phil_go`는 3D에서 안 씀 |
| 2026-12-18 | 시뮬레이션이 걷게 하는 필·NPC는 1분 처리 결과(구간 시작·끝 분)를 내비 경로 위로 보간 | 3D가 규칙을 바꾸지 않음 — 3D idle 하루 = 텍스트 idle 하루 |
| 2026-12-18 | 문짝 충돌은 필 기준 (열쇠 있음·그 장소 안이면 열림) | NPC는 1분 처리가 문을 판정 · 잠긴 방에서도 안에서는 나갈 수 있어야 함 |
| 2026-12-18 | 3D 화면은 `PlayText`를 3D 모드로 겹쳐 씀 | 시간·창·집중 모드·기록 코드 한 벌 |
| 2026-12-18 | 잠 = 깰 시각을 고르고 한 번에 경과 · [일어나기] 없음 · 집중 모드 잠·레일 `auto`는 가장 긴 칸 하나 (system SL3~SL5·FO6·RL6 바꿈) | 사용자 결정 — 빨리 감기로 기다릴 일이 없고, 깰 시각은 미리 고르므로 중간에 누를 버튼이 필요 없음 |
| 2026-12-19 | G6을 먼저 끝내고 고칠 점·버그는 그 뒤 한 번에 | 사용자 결정 |
| 2026-12-19 | G6 일곱 묶음 · G6a 정할 점 ⭐11 (3장) | 책갈피가 레일 단계 5·6을 막고 있어 먼저 · 기능이 다 생긴 뒤 화면 정리 |
| 2026-12-19 | 재실행 기록의 자리 = 분 처리 횟수 (시각이 아님) | 집중 모드 대기·대화로 같은 분에 처리가 여러 번 불림 — 횟수까지 같아야 세상이 같음 |
| 2026-12-19 | 책갈피 = 바탕 ① + 그 순간까지의 재실행 기록 · 불러오기 = 재현 뒤 기억만 지금 값으로 | 세상 전체를 저장하지 않음 · 저장 파일 이어하기와 같은 재현 코드 |
| 2026-12-19 | 06:00 기상 반응 `mo001_wake`를 대화로 엶 (시간 안 흐름) | WK1·WK3 · 단계 5 책갈피 해금 줄이 여기 있음 |
| 2026-12-19 | G6b 정할 점 ⭐14 (3장) · 아이템 상태는 `Items` 한 곳 · 열쇠 = 몸에 지닌 것 · 최종 스탯 함수 하나 | 거래·훔치기(G6c)·전투(G6d)가 같은 자리를 씀 |
| 2026-12-19 | 차 안 보관함은 열린 차 문 앞에서도 — system BX6 예외 (G6b 결정 대기 1 ⭐대로) | 브루스가 수송차 밖에서 돈가방 칸을 씀 |
| 2026-12-19 | G6f 정할 점 ⭐12 (3장) · 엔딩 컷신은 끝난 하루 상태로 판정 · 소리 없이 글귀 | CH9 기억 갈래 · 소리 파일 없음 |
| 2026-12-19 | G6e 정할 점 ⭐13 (3장) · 엿듣기는 플레이어 모드에서만 · 그래픽 노블 참여자 = 대사 화자 포함 | 대역 필 하루 검증을 그대로 · 공동 구간 밖 대화 상대도 판정 |
| 2026-12-19 | G6d 정할 점 ⭐12 (3장) · 전투 = 합 단위 로직 (1합 = ai_attack_sec초) · 맞은 반응 = 내장 행 call | 텍스트·3D·재현·봇이 같은 로직 · 기존 트리거 call 구조 재사용 |
| 2026-12-19 | G6c 정할 점 ⭐14 (3장) · 돈가방 털기 = 주인 있는 바닥 아이템 줍기 = 훔치기 · 성장 한도는 모든 필 성장에 | plan 8.3 "토미 틈 + 카드로 시선 돌리기 → 훔치기 판정"을 npc_011 drop/take 흐름 그대로 |

---

## 8. 화면 목록

**게임 안 화면** — 규칙은 system.md에 있음

| 화면 | 규칙 |
|---|---|
| 원형 메뉴 (상호작용 고르기) | 5.1 · TS3 |
| 대화 · 그래픽 노블 엿듣기 | 7장 · 7.2 |
| 소지품 | PI2 |
| 교환 (거래·훔치기) · 보관함 | XC · BX7 |
| 일지 (루프별 탭) | JN7 · WK12 |
| 스탯 (`값 / 상한` · 오늘 성장) | GR4 |
| 책갈피 | 6.4 BM |
| 하루 끝 연출 | LE2 · WK2 |
| 컷신 | CS |

**게임 바깥 화면** — 결정 ✅ (2026-12-18 G4 ⭐12) · 타이틀·프로필은 G6a-1에서 만듦 · 설정·엔딩 목록·일시정지 메뉴는 G6f

| 화면 | 정해진 규칙 | 결정 |
|---|---|---|
| 타이틀 | — | 이어하기 · 새 게임 · 설정 · 끝내기 · 엔딩 목록은 하나라도 본 뒤 나타남 |
| 프로필 선택 | `save_profiles`개, 각각 별도 게임 (SV2) | 3칸 · 이름 자동(프로필 1~3 + "루프 N · 단계 N") · 지우기는 확인 창 한 번 |
| 일시정지 메뉴 | 일지·스탯·소지품·책갈피 화면은 있음 | 탭으로 모음 (일지·스탯·소지품·책갈피·설정) + 단축키로 그 탭 바로 열기 |
| 설정 | — | 음량(전체·음악·효과) · 조작(키 바꾸기) · 화면(전체 화면·글자 크기) · 언어는 로컬라이징 보류 |
| 엔딩 목록 | 본 엔딩 목록 저장 (ED5) | 타이틀에서 봄 |

---

## 9. 열린 질문

- ~~JSON 모양~~ → 5장 (2026-12-18)
- ~~조건식을 Godot `Expression`에 넘기는 모양~~ → 5장 "조건식 다시 쓰기" (2026-12-18)
- ~~(G3) 대사 `ctl` 흐름을 파이썬이 도착 행 번호로 풀지~~ → 파이썬이 풂 (G3a `dialogues.py`)
- ~~묶음 안 label `sleep`·`free` 예약어~~ → G2b에서 이름 바꿈 (3장)
- ~~(G2c) 레일 시트 자체 `label` 예약어~~ → 예약어 검사 없이 같은 레일 안 중복만 오류 (G4 결정 11)
- (나중) 내보내기(빌드) 때 `data/*.json`을 넣는 설정 · 한글 글꼴
