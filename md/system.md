# 시스템 정리 문서

> 기본 방향: **게임의 거의 모든 컨트롤을 CSV 데이터 시트로 한다.**
> 표시: `✅ 결정` / `💬 논의` / `❓ 미정`

## 0. 기본 원칙 ✅

- **CSV 제작 ①~⑧이 끝나(2026-12-16) 이제 `csv_edited/`가 최신 설정**이다. 이 문서·`plan.md`와 CSV가 다르면 CSV를 따르고 문서를 고친다 (CSV가 틀려 보이면 따로 검토). (`plan.md` = 이야기 기준 문서)
- 데이터의 실제 값은 CSV에만 둔다. 이 문서에는 **규칙과 구조**만 적는다.
  - 값(기본값·보정치·행동 목록 등)을 문서에 다시 적지 않고 **어느 CSV의 어느 컬럼인지**만 가리킨다 → 두 곳이 어긋나지 않음. 숫자는 `config.csv` 상수 이름으로 (CF4)
- **규칙 번호**: 규칙 묶음마다 **문서 전체에서 고유한 접두어** (`TR4-3` = 트리거 규칙 TR4의 3번째 항목). 접두어 목록·옛 번호 대응은 [부록 E](#부록-e-결정-이력번호-대응표)
- **예시**: 코드 블록 예시는 모두 **설명용(가상 예)** 이다. 실제 CSV에 들어 있는 예시에만 `csv_edited/…` 파일을 적는다
- 파이썬 검사 전체 목록 → [부록 D](#부록-d-파이썬-검사-목록) / 루틴·대사 작성 요약 → `md/cheatsheet.md`

| 폴더 | 용도 |
|---|---|
| `csv/` | **작성용** CSV (구글 시트에서 받은 그대로) |
| `game/data/` | **실행용** JSON (파이썬이 생성, **직접 수정 금지**) |
| `csv_edited/` | 규칙에 맞게 수정한 정리본 (원본과 같은 파일 이름) — **지금의 변환 원본** (③ 시트 시스템 뒤 `csv/`로 바꿈) |
| `game/` | Godot 프로젝트 — 진행은 `md/godot.md` |
| `tools/convert/` | 변환 스크립트 |
| `map/` | 임시 지도 (색·선은 의미 없음) |
| `md/` | 기획·시스템 문서 |

---

## 1. 데이터 시트 공통 규칙

### 1.1 데이터 파이프라인 ✅

```
지금 (① Godot 진행 · ② CSV 구조 확정):
  csv_edited/ 작성용 CSV ─(파이썬 변환 tools/convert)→ game/data/ 실행용 JSON → Godot 로더

③ 시트 시스템 뒤:
  구글 시트 ─(파이썬 다운로드)→ csv/  작성용 CSV
                   ─(파이썬 변환)→ game/data/ 실행용 JSON → Godot 로더
```
- 진행 순서·변환 원본을 바꾸는 시점은 `md/godot.md` (2026-12-17)

- **작성용은 작성 편의 우선, 실행용은 시스템이 읽고 실행하기 편한 형태.** 둘은 파이썬이 변환한다.
- 시트(탭) 하나 = 작성용 CSV 하나 = 실행용 JSON 하나
- Godot은 `data/`의 JSON만 읽는다. 작성 규칙(`!`, 라벨, 빈칸 등)이 늘어나도 Godot 코드는 바뀌지 않는다.

**파이썬 — 다운로드 단계**
- UTF-8(BOM 없음) + LF 줄바꿈으로 저장
- 셀 안 줄바꿈, 앞뒤 공백 제거

**파이썬 — 검증 단계** (문제가 있으면 변환하지 않고 시트·행·컬럼 출력)
- 타입 검사 (`int`, `enum` 값)
- `id` 중복, `sheet_num` 중복
- `ref:` 참조 값이 대상 테이블에 있는지
- 루틴: `label` 참조·중복, 조건식 문법·변수명·`id`, 실패 코드, 시간 규칙 (4장)

**파이썬 — 변환 단계**

| 작성용 | 실행용 |
|---|---|
| `label` 이름으로 점프 | 행 번호로 변환 |
| 빈 `next`/`else`/`fail` | 실제 다음 행 번호로 채움 |
| `09:00`, `!09:00` | 분 단위 숫자(`540`) + 강제 시작 여부 분리 |
| 조건식 | Godot `Expression`이 바로 읽는 형태 (문자열 따옴표, 시각 숫자 변환) |
| 메모 컬럼(`_`), 3행 설명 | 제거 |
| - | 원본 시트 이름·행 번호 함께 저장 (오류 추적용) |

**주의**
- `data/`는 생성물. 손으로 고치지 않는다.
- 루틴을 수정하면 행 번호가 바뀐다 → 세이브는 "가장 가까운 `label` + 몇 칸 뒤"로 저장하거나, 데이터 버전이 다르면 세이브 무효 (개발 중)

> ⏸ 구글 시트 다운로드 방식과 파이썬 스크립트는 **사용자 지시가 있을 때 진행**.

### 1.2 시트 헤더 규칙 ✅

| 행 | 역할 |
|---|---|
| 1행 | 컬럼 키 (영문 snake_case) — 코드가 이걸로 접근 |
| 2행 | 타입 |
| 3행 | 한글 설명 (로더는 무시) |
| 4행~ | 데이터 |

| 타입 표기 | 의미 | 예 |
|---|---|---|
| `int` / `float` / `bool` | 숫자 / 참거짓 | `35`, `TRUE` |
| `string` | 문자열 | `필` |
| `enum:a\|b\|c` | 정해진 값 중 하나 | `enum:m\|f\|none` |
| `ref:테이블` | 다른 테이블의 `id` 참조 | `ref:place` |
| `list:종류` | 여러 값을 `\|`로 구분 | `absent\|busy` |
| `time` | 시각 `HH:MM` (자정 넘으면 `25:30`), 강제 시작 `!HH:MM` | `07:30` |
| `expr` | 조건식·식 (4.5) | `loop >= 3` |

- `_`로 시작하는 컬럼 = 메모 컬럼. 게임은 무시한다.
- 첫 셀이 `#`으로 시작하는 행 = 주석 행. 무시한다.
- 셀 안 줄바꿈 금지. 여러 항목은 ` / `로 구분.

### 1.3 키(ID) 규칙 ✅
- 다른 테이블에서 참조할 때는 **`id`(문자열)** 를 쓴다.
- `num`은 정렬·보기용. 참조에 쓰지 않는다.
- `id`는 영문 소문자·숫자·`_`만, 테이블 안에서 중복 금지.
- `character` · `event` · `place` · `item` · `shop` · `container`의 `id`는 **모든 테이블을 통틀어** 중복 금지 (4.10 ET2, 아이템·상점 5.4).

### 1.4 Godot 주의
- 게임은 `data/`의 JSON만 읽으므로 CSV 임포트 문제는 없다. 단, `csv/` 폴더가 Godot 프로젝트 안에 있으면 Godot이 CSV를 번역 파일로 임포트하려 함 → 프로젝트 밖에 두거나 `.gdignore` 파일을 넣는다.


### 1.5 조절 상수 — `config.csv` ✅
플레이하며 조절할 **전역 숫자**를 한 장에 모은다 (분야는 `group` 컬럼으로 구분, 시트를 늘리지 않음).

```
id, group, type, value, unit, _desc
string, enum:time|combat|move|trade|steal|item|dialog|ui|body|save|grow|story, enum:int|float|bool|time, string, string, string
```

| # | 규칙 |
|---|---|
| CF1 | 조절이 필요한 전역 숫자만. 인물·아이템별 값은 원래 테이블 (스탯 기본값 `stat.csv`, 상태 보정 `stat_mod.csv`) |
| CF2 | 조건식에서 `cfg.이름`으로 **읽기만** (`self.aggression >= cfg.fight_min`). `set`으로 바꾸면 오류 |
| CF3 | 로직 배율은 **정수 퍼센트** (`75` = ×0.75) → 소수 오차 없이 결정성 유지. 실제 초·미터처럼 연출 전용 값만 `float` |
| CF4 | `system.md` 규칙에는 숫자 대신 **상수 이름**을 적음 → 값을 바꿔도 문서는 그대로 |
| CF5 | 파이썬 검사: 정의 안 된 `cfg.` → 오류 / 아무도 안 쓰는 상수 → 경고 |
| CF6 | **숫자를 그대로 쓸 수 있는 경계**: plan.md에서 "값은 CSV"라 한 **이야기 문턱**(plan.md 부록 4)과 **두 곳 이상이 같이 쓰는 숫자**는 `cfg`. 한 행에서만 쓰는 연출용 비교(`radio_smash`의 `loop >= 10`, 설명용 예시)는 숫자 그대로 허용. 회색 선택지·행동의 `locked` 문턱은 한 곳뿐이어도 `cfg` (7.7 CH2) |
| CF7 | **이름 끝말**: `_minutes` 분 · `_sec` 초 · `_pct` 퍼센트 · `_min`/`_max` 최소·최대 · `_cap` 상한 · `_per_h`·`_per_min` 단위당 (`_min`을 "분"으로 쓰지 않음) |

- 파일: `csv_edited/config.csv` (분야 `time·combat·move·trade·steal·item·dialog·ui·body·save·grow·story` — `save` 저장·책갈피, `grow` 성장, `story` 이야기 문턱) / 시각 값은 `type` = `time` (예: `day_end` = `30:00`)


### 1.6 시트 이름 번호 — 세 자리 ✅
| # | 규칙 |
|---|---|
| SN1 | 시트 이름·대화 id의 `sheet_num`은 **항상 세 자리** (`{nnn}` = `009`, `015`) → 시트 목록 정렬이 맞음 |
| SN2 | `character.csv`·`event.csv`의 `sheet_num` 칸은 그대로 **정수** (구글 시트가 `009`를 9로 바꾸므로). 세 자리는 이름에만 |
| SN3 | 999 초과 → 오류 |

| 종류 | NPC | 이벤트 |
|---|---|---|
| 루틴 시트 | `npc_015` | `event_001` |
| 트리거 시트 | `npc_015_trg` | `event_001_trg` |
| 대사 시트 (7.8) | `dlg_015`, 조각 `dlg_015_work` | `dlg_e001`, 조각 `dlg_e001_speech` |
| 대화 id (7.8) | `tk015_work` | `ove001_speech` |

---

## 2. 캐릭터 테이블 (`character.csv`)

| 키 | 타입 | 설명 |
|---|---|---|
| `num` | int | 순번 |
| `id` | string | 고유 키 |
| `kind` | enum: `player` `npc` `object` `animal` | 종류 (라디오 = `object`, 마못 = `animal`) |
| `name` | string | 이름 |
| `age` | int | 나이 |
| `sex` | enum: `m` `f` `none` | 성별 |
| `occupation` | string | 직업 |
| `home` | ref:place | **자는 방** — 집 안의 침실·아이방까지 적음 (예: `house_gus_amy`, 3장 RM6). 묶음 `go_home`이 여기로 감 |
| `bed` | string | **잘 침대** = `home`의 `bed_` spot (4.14 SP9). 묶음에서 `{self.bed}` (6.1 BD3). `spot.csv`에 있는 이름 (SP16). 침대 없는 캐릭터(라디오·마못)는 비움 |
| `sheet_num` | int | **행동 루틴 문서 번호** — 테이블 안에서 고유. 시트 이름 `npc_{nnn}` (4.10 ET1). 필(`player`)은 루틴 시트가 없고 대사 시트 `dlg_001`에만 씀 (ET1-3) |
| `name_eng` | string | 이름 영문 |
| `occupation_eng` | string | 직업 영문 |
| `_nick` / `_personality` / `_note` | 메모 | 호칭 / 성격 / 특이사항 |

---

## 3. 장소 테이블 (`place.csv`)

| 키 | 타입 | 설명 |
|---|---|---|
| `num` | int | 순번 |
| `id` | string | 고유 키 |
| `kind` | enum: `room` `building` `outdoor` `vehicle` | 방 / 건물 / 야외 / 차 (VH) |
| `name` | string | 장소 이름 |
| `parent` | ref:place | **나가면 도착하는 곳** |
| `owner` | ref:character | 소유주 (거주자와 다를 수 있음). **주인 표시만** — 열쇠와 무관 (3.1 KY4·KY5). 주인이 없으면 비움 |
| `lock_init` | enum: `open` `locked` `sealed` | **루프 시작 시 문 상태**. 비우면 `open` (3.1) |
| `scene` | string | **Godot 장면** — 비우면 `{id}` (SC1~SC3) |
| `name_eng` | string | 장소 영어 |
| `_note` | 메모 | |

**규칙 ✅**
- 모든 건물은 `(장소)앞` 공간을 가진다. id = `{건물 id}_front` (숙소는 `lodg_front`)
- 건물의 `parent` = 그 건물 앞. 방의 `parent` = 바깥 방/복도.
- 야외 장소는 `parent`가 없다. 야외끼리의 이동은 연결 테이블(3.2)이 담당.
- 영업시간·출입 제한은 컬럼으로 두지 않고, **열쇠를 가진 인물이 열고 잠근다** (NPC 루틴 행동).

**건물 안의 방 (RM)** ✅

| # | 규칙 |
|---|---|
| RM1 | **건물 id = 입구 공간** (`house_gus` = 거스집 거실, `hospital` = 병원 로비). 다른 방은 그 안쪽에 붙음 → 루틴·상점·보관함이 쓰는 건물 id는 그대로 |
| RM2 | 방 id = **`{건물 id}_{방 이름}`**. 방 이름 단어: `_bedroom` 침실·부부방 · `_{아이 id}` 아이방 · `_bath` 화장실 · `_living` 거실(입구가 따로 있을 때) · `_kitchen` 주방 · `_storage` 창고 · `_exam` 진료실 · `_ward` 병실 · `_office` 상담실·사무실 · `_studio` 작업실 · `_hall` 홀 · `_rectory` 사택 · `_tower` 종탑 · `_cell` 유치장 · `_lesson` 레슨실. 숙소는 예외 (`lodg_` 접두어) |
| RM3 | 방의 `parent` = 그 방을 나가면 도착하는 곳 (보통 입구 공간, 안쪽 방은 거실 등) |
| RM4 | 방의 `scene` = 건물 id (한 장면 안의 여러 장소, SC2) |
| RM5 | 방 문은 기본 `open`. 잠그는 방(창고·사택·종탑 등)만 `locked` + 그 방을 여는 열쇠 아이템 |
| RM6 | `character.csv`의 `home` = **자는 방** (침대 `bed`는 `home` 안의 `bed_` spot, 6.1 BD3) |
| RM7 | `name` = **건물 이름 + 방 이름** (`거스집 거실`, `병원 진료실`) — 일지·화면에 보이는 이름 |
| RM8 | **열린 통로**(문짝 없는 문, `place_link`의 `opening` = TRUE): 복도·뚫린 거실처럼 벽 없이 공간만 나눔. 로직은 문과 같음 (그 선으로 드나듦). **열린 통로가 있는 장소는 잠글 수 없음** — `lock_init` = `open`, `lock` 대상 불가. 파이썬 검사: 열린 통로가 있는 장소가 `locked`·`sealed`로 시작하거나 `lock` 대상 → 경고 |
| RM9 | **같은 공간** = 같은 장소 + **열린 통로로 바로 이어진 장소** (한 단계만). **보기·듣기 판정**에만 씀: 엿듣기·`bark`·기억 (7.5) · 일지 (JN1) · 목격 (WT1·WT8·WT10) · 훔치기 들킴 (BX9) · 엿듣기 들키기 (OH1). **행동 대상은 그대로 같은 장소**: `talk`·`give`·`near()`·상점 영업(SH4)·공동 구간(GB2) 등. 장소 구조만으로 정해지므로 결정적 |
| RM10 | 위치 인식: NPC = 루틴이 가진 장소 id. **필 = 서 있는 곳을 덮는 가장 작은 장소** (방이 있으면 방, 방에 덮이지 않은 곳이면 입구 공간). 문·통로 선을 넘는 순간 바뀜 (TL5). Godot 장소 영역(Area3D)의 크기는 배치(`map/layout.json`)에서 가져옴 |
| RM11 | **울타리 야외**: 입구를 둔 야외 장소(공원 등)는 테두리가 울타리 — **입구로만 드나듦**, 다른 곳으로 가는 길에 입구로 들어가 입구로 나가는 가로지르기는 됨. 입구는 문짝 없는 통로라 잠그지 않음 (RM8). 울타리는 **이동만 막고 보기·듣기는 막지 않음** (RM9 그대로). `(건물)앞`은 길과 같아 울타리 없음. 입구가 없는 야외는 테두리 전체가 열려 있음. Godot 맵에서는 울타리 충돌로 같게 만듦 |

**차 (VH)** ✅ — 차는 **움직이지 않는 장소**. 달리는 모습은 보여 주지 않음 (차량 운행 시스템 없음)

| # | 규칙 |
|---|---|
| VH1 | `kind` = `vehicle`: 방처럼 들어가는 공간. `parent` = **주차된 야외 장소 (고정)** → 차 한 대에 주차 자리 하나 |
| VH2 | 문은 기존 잠금 규칙 그대로 (열쇠 아이템 `key_…`, `lock`·`unlock`) |
| VH3 | **떠남 = `seal`** (`end` = 돌아오는 시각, 자동 해제). 봉인된 차 = 마을 밖으로 나감 → 겉모습을 숨기고 안의 인물도 화면에서 빠짐 |
| VH4 | 떠날 때·돌아올 때는 엔진 소리와 함께 사라짐/나타남. **필이 안에 있으면 컷신** `{차 id}_leave`·`{차 id}_return` (형식은 6.3 WK15·CS1) |
| VH5 | 수금처럼 여러 곳을 도는 일은 **사람이 걸어서** 함 (차는 제자리) |
| VH6 | **필은 운전하지 않음**. 차의 봉인(떠남)은 **NPC 루틴만** 시작함 → 필은 차로 마을을 빠져나갈 수 없음 (탈출 불가 장치, plan.md 4.2). 마을밖 출구(`town_exit`)는 들어가 볼 수 있는 **막다른 장소** — 그 너머 장소가 없음 (바리케이드는 살펴보기 대사) |

- 차: `cash_truck`(피아노학원앞, 브루스, 안에 `box_cash_truck_cargo`) · `van`(중계차앞, 리타). 노라의 차는 숙소앞의 배경 모델 (장소 아님)

**CSV 정리 방식** — `#──────────` 구역 주석 행으로 나눔 · 구역 안은 **바깥 → 안쪽** (건물앞 → 입구 공간 → 방) · `num`은 구역마다 100 단위 (숙소 100번대 … 차 1800번대, 끼워 넣어도 다른 번호 그대로) · `place_link.csv`도 같은 구역 주석, 야외끼리 연결은 맨 아래

**장면 — `scene`** ✅ (SC1~SC3)

| # | 규칙 |
|---|---|
| SC1 | `scene` 비우면 `{id}` 장면 (`res://places/{id}.tscn`) |
| SC2 | **여러 장소가 한 장면을 함께 씀** (숙소 방·복도·로비·식당 = `lodging`, 건물 안의 방 = 건물 id 장면 RM4). 장면 안에서 장소마다 노드 `Places/{place id}` → 그 아래 `Spots`·`ItemSpots` |
| SC3 | 로직은 장소 id만 (장면은 연출 정보, SP1). 파이썬 검사: Godot 도구가 내보낸 목록에 장소 노드가 없음 → 오류 |

```
숙소1~4·욕실 → 숙소복도 → 숙소로비 → 숙소앞
숙소식당 → 숙소로비
각 방 → 입구 공간(건물 id) → (건물)앞      예: 거스집 에이미방 → 거스집 거실 → 거스집앞
피아노학원 부부방·토미방·화장실 → 피아노학원 거실 → 레슨실 → 피아노학원앞
차 → 주차된 야외 장소                      예: 현금 수송차 → 피아노학원앞
```

### 3.1 잠금 — 문 상태와 열쇠 ✅
- 권한 = **그 장소의 열쇠 아이템 소지 여부** (아이템은 5.4)

**문 상태 세 가지**

| 상태 | 들어오기 | 나가기 | 행동 | 예 |
|---|---|---|---|---|
| `open` | ⭕ | ⭕ | `unlock` | 평소 |
| `locked` | ❌ | ⭕ | `lock` | 영업 끝난 식당, 늦게 오는 사람 막기 |
| `sealed` | ❌ | ❌ | `seal` | 유치장, 감금 |

- 막혔을 때 실패 코드는 들어오기·나가기 모두 **`locked`** (FA1)
- 조건식에서 `장소id.state`로 읽음 (예: `police_station_cell.state == sealed`)
- 루프 시작 시 `place.csv`의 `lock_init`으로 초기화

**열쇠 소지자**

| # | 규칙 |
|---|---|
| KY1 | 열쇠 소지자는 잠긴 문을 **통과** 가능, 문 상태는 유지 (`unlock` → `move` → `lock`을 따로 쓰지 않음) |
| KY2 | `escort`와 공동 구간 `move`(4.10 GC6)는 **데려가는 사람의 열쇠로** 함께 통과 |
| KY3 | 열쇠 소지자는 **안에서도** `unlock` 가능 (자기 열쇠로 탈출) |
| KY4 | **자동 열쇠 없음** ✅ (2026-12-02): 잠긴 곳은 **주인·사는 사람이라도 열쇠 아이템**(`item.csv` `key_for`)이 있어야 통과 (KY1~KY3). 사는 사람·일하는 사람에게 `item_init.csv`로 열쇠를 나눠 줌 (한 열쇠가 여러 곳: `key_bar` → `bar\|bar_storage`). 필은 **자기 방 열쇠 `key_lodg_rm1`을 들고 루프 시작** (IN6 예외). 필이 남의 집에 들어가려면 문 두드리기 · 자물쇠 따기 · **열쇠 훔치기**. 보관함도 같음 (5.4 BX5) |
| KY5 | `owner` = **주인 표시** (누구의 장소인지 → 훔치기·목격 판정, 대사, 관계). 열쇠와 무관. 상점처럼 주인이 없으면 비움 |
| KY6 | 파이썬 검사: 잠긴 장소가 누군가(`npc`)의 `home`인데 그 사람에게 그 열쇠가 없음 → **오류** / 잠긴 장소·보관함을 여는 열쇠가 어디에도 없음 → 경고 (IN7) |
| KY7 | **필의 문 잠그기·열어 두기** (2026-12-15): `player_action` `lock_door`·`unlock_door` — 필이 열쇠를 가진 문(`key(phil, 장소)`)만, 1분. KY1대로 지나가기만 하면 문 상태가 그대로라 손님을 들이거나(열어 둠) 쫓아오는 사람을 막으려면(잠금) 따로 해야 함. NPC는 `lock`·`unlock` 행동 (예: 데비가 도망친 밤 프레드 추적, plan 9.6) |

**처음 문 상태·주인 (초안)** ✅
| 장소 | `owner` | `lock_init` | 이유 |
|---|---|---|---|
| `lodg_rm1~4` | `martha` | `locked` | 객실 — 묵는 사람(각 방 열쇠)과 마사(마스터키 `key_lodging`)만 통과 → 리타의 방에 들어가는 것이 과제 |
| `lodg_hall`·`lobby`·`dining` | `martha` | `open` | 민박 공용 |
| `lodg_owner` | `arthur` | `open` | 숙소 주인방 (아서·마사). 문이 열려 있음 |
| `house_ned`·`frank`·`fred`·`claire`·`nancy`·`gus` | 각 거주자 (`house_gus` = `gus`) | `locked` | 개인 집 — 가족마다 `key_house_…` (집 안의 방은 `open`, RM5) |
| `piano_acad` | `maria` | `locked` | 집이자 학원 → 마리아 루틴이 수업 때 엶 |
| `psych_clinic` | `claire` | `locked` | 클레어 출근 때 엶 |
| `restaurant` | (비움) | `locked` | 루시가 `key_restaurant`로 엶 |
| `hospital` | `fred` | `locked` | 프레드가 엶 |
| `police_station` | (비움) | `open` | 24시간 |
| `police_station_cell` | (비움) | `sealed` | |
| `bar` | `gus` | `locked` | 거스 출근 때 엶 |
| `general_store` | `olive` | `locked` | 올리브 출근 때 엶 |
| `church` · `church_tower` · `church_rectory` | `samuel` | `locked` | 사무엘이 엶. 종탑·사택은 교회 안 방 |
| `bar_storage` / `general_store_storage` | `gus` / `olive` | `locked` | 창고 |
| `cash_truck` / `van` | `bruce` / `rita` | `locked` | 차 (VH) |
| 야외 전체 | (비움) | `open` | |

- `locked`로 시작하는 가게는 **여는 사람의 루틴에 `unlock` 노드** 필요 (없으면 DL2·IN7 경고) → NPC 루틴 작성 때

**교착(영원히 갇힘) 방지**

| # | 규칙 |
|---|---|
| DL1 | `seal`은 선택적으로 `end` = **자동 해제 시각** (그 시각에 `open`) |
| DL2 | 파이썬 검증: `seal`된 장소를 여는 `unlock`·`end`·열쇠 소지자가 없으면 **경고** |
| DL3 | 갇힌 NPC의 `move`는 `locked` 실패 → `fail` 분기에서 `wait_until`로 기다리게 작성 (권장 패턴) |
| DL4 | 루프 변경 시 모든 장소가 `lock_init`으로 돌아감 |

```
프랭크 시트 (필 체포)
action | target         | param        | duration
escort | phil           | police_station_cell |           ← KY2: 프랭크 열쇠로 함께 들어감
move   | police_station |              |           ← KY1: 프랭크만 나옴, 유치장은 sealed 유지
stay   |                |              | 180
unlock | police_station_cell   |              |           ← 석방
```
- 필이 갇힌 동안: 기다림 / 열쇠 아이템으로 탈출(KY3) / 대화로 설득 → 프랭크 시트 분기 / 루프 종료까지 갇힘

### 3.2 장소 간 연결·이동 시간 — `place_link` ✅
장소끼리 어떻게 이어지고 몇 분 걸리는지. NPC 루틴·시간 계산의 기반이며, **연결 테이블과 이동 시간 테이블을 하나로** 둔다 (같은 연결이 두 곳에 생기지 않게).

**원칙: 자동 계산 + 확정 컬럼**
- Godot 도구가 문·출구 마커로 **연결**을 찾고, 길찾기 경로 길이 ÷ `walk_speed` ÷ `sec_per_min`(5.3)으로 **분 값**을 계산
- 루틴을 맞춘 구간은 사람이 `fixed`에 값을 넣어 고정 → 맵이 바뀌어도 그 구간은 흔들리지 않음

**쓰는 주체 분리** (한 칸에 쓰는 주체는 하나)
| 대상 | 쓰는 주체 |
|---|---|
| `travel_auto.csv` (생성 파일) | Godot 도구만. 사람이 고치지 않음 |
| 시트의 `fixed` 칸 | 사람만 |
| 시트의 `auto` 칸 | 파이썬만 (확인용 표시) |

- 흐름: Godot → `travel_auto.csv` → 파이썬이 시트 `auto` 칸 갱신·`fixed` 우선 적용 → `data/` (구글 시트 작업은 지시 대기)

```csv
from,to,auto,fixed,oneway,opening,_note
ref:place,ref:place,int,int,bool,bool,string
출발,도착,자동 계산(분·파이썬이 채움),확정(분·비우면 auto),한 방향만,열린 통로(RM8·RM9),메모
lodg_front,town_square,4,5,FALSE,FALSE,아침 행사 루틴에 맞춰 확정
lodg_hall,lodg_lobby,1,,FALSE,TRUE,복도 ↔ 로비 = 열린 통로
```

| # | 규칙 |
|---|---|
| TL1 | 사용 값 = `fixed`가 있으면 `fixed`, 없으면 `auto`. 정수 분, 최소 1, 올림 |
| TL2 | 한 줄 = 양방향. 방향마다 다르면(계단·비탈) 반대 방향 줄을 따로 두고 `oneway` = TRUE로 덮어씀 |
| TL3 | 붙어 있지 않은 장소 사이 = 로직이 **최단 경로의 합**. 같은 길이면 행 순서 (결정적) |
| TL4 | 이동속도 단계(5.2 MV `speed_fast_pct` / `speed_slow_pct`)는 최종 사용 값에 적용 |
| TL5 | 필은 3D에서 실제로 걸으므로 영향 없음 (필의 장소는 실제 위치로 바뀜) |
| TL6 | 파이썬 검사·보고 — 아래 |
| TL7 | `opening` = 그 연결이 **열린 통로**(문짝 없는 문)인가 (3장 RM8·RM9). 비우면 FALSE. 배치 편집기(지금)·Godot 도구(나중)가 채움 |

**파이썬 검사·보고**
- **차이 경고**: `fixed`와 `auto` 차이가 `link_warn_pct`% 또는 `link_warn_minutes`분 이상 → 경고 (NPC가 확정 시간에 맞춰 걷는 속도를 바꾸므로 3D에서 어색해짐 → 맵을 고칠지 확정 값을 고칠지 결정)
- **변경 보고**: 지난번 대비 `auto` 변화 (`lodg_front ↔ town_square 4 → 6분`) + 그 구간을 지나는 NPC 노드 중 시각이 빠듯한 노드(`start`·`end` 마감)를 함께 표시
- **일괄 확정**: 명령 하나로 비어 있는 `fixed`에 현재 `auto`를 복사 (출시 전 고정용)
- 연결이 `place.csv`의 `parent` 구조와 맞지 않음 / 연결 없는 장소·고립된 장소 → 오류
- 방 ↔ 출구 이동도 모든 연결을 측정하므로 함께 들어감
- **임시 데이터**: `csv_edited/place_link.csv` 96행 (구역 주석 제외) — 값은 `auto`에만 (`fixed` 비움 → Godot 도구 첫 실행 때 덮어씀), `_note`에 `임시`. 방·건물 연결은 `parent` 그대로, 야외 연결은 `map/map.png` 배치를 보고 추측 (윗길·아랫길·왼쪽 길·오른쪽 길)
- **임시 계산 도구 (2026-12-01)**: 맵이 생기기 전까지는 `map/` 배치 편집기가 Godot 도구 대신 연결·`auto`를 계산 (길·(건물)앞·야외만 걸을 수 있고 건물·방·차는 문으로만 드나듦 — 동선 규칙 W1~W7은 `map/README.md`). `fixed`·`oneway` 행은 건드리지 않음

---

## 4. 루틴 시스템

### 4.1 목표 ✅
- 모든 NPC가 각자의 루틴으로 움직인다.
- 플레이어의 개입·대화로 루틴이 분기되고, 그 결과가 다른 NPC 루틴에도 퍼진다 (나비효과).
- **같은 행동 → 항상 같은 결과** (결정성).
- 루틴은 NPC별 CSV에 **행동 노드 순차 실행** 방식으로 작성 (`sheet_num` = 루틴 문서 번호).
- 대화는 별도 다이얼로그 CSV. 노드의 `talk_id`(참여)·`overhear_id`(엿듣기)로 연결해 실행 (7장).
- 게임은 3인칭 3D, 대화는 그래픽 노블 방식 (대화 중 시간 정지).

### 4.2 노드 시간 — 혼합 방식 ✅
- 노드에 **시각이 있으면** 그 시각까지 대기 후 실행.
- **비어 있으면** 이전 노드가 끝나자마자 실행.
- → 고정 일정(09:00 행사)과 연쇄 행동을 함께 표현. 개입으로 생긴 지연은 시각이 빈 노드를 따라 자동으로 뒤로 밀린다.

### 4.3 분기 — 분기 노드 + 트리거 ✅
- **분기 노드**: 순서대로 진행하다가 그 지점에서 조건 검사.
- **트리거**: 노드 진행과 무관하게 조건을 계속 감시하다가, 참이 되면 진행 중인 노드를 끊고 지정 노드로 점프.
- 트리거의 세부 정책은 **4.12 트리거 시트**

### 4.4 NPC 처리 — 장소 단위 계산 ✅
**원칙: 결과는 항상 로직이 정하고, 3D는 보여주기만 한다.** (보고 있든 안 보고 있든 동일)

| 구분 | 내용 |
|---|---|
| 로직 시계 | 고정 단위(게임 1분)로 진행. 프레임 속도와 무관 |
| 위치 | 장소 + 이동 중이면 **경로 진행도(%)** 까지 기록 → 플레이어가 중간에 와도 길 위 정확한 위치에 등장 |
| 이동 시간 | `place_link`의 분 값. **Godot 내비게이션 경로 길이 ÷ 걷는 속도로 뽑아서** 3D와 자연스럽게 일치 |
| 3D 표현 | 플레이어 근처에서만 3D 캐릭터 생성. 작은 지연은 걷는 속도 ±`sync_speed_pct`%로 흡수(연출 전용), 크게 어긋나면 **카메라 밖에서만** 위치 보정 |
| 플레이어 개입 | "언제·누구에게·무엇을"의 **이벤트**로 로직에 입력 (말 걸기, 때리기, 물건 주기…). 이동 중인 NPC에게도 가능 |
| NPC 간 상호작용 | 같은 시각에 같은 장소/같은 길 위 → 만남 판정. 다른 NPC 대기, NPC끼리 대화 가능 |
| NPC끼리 대화 | 플레이어가 보고 있으면 그래픽 노블 연출, 아니면 결과(변수 변경)만 적용 |
| 무작위 | 필요하면 루프마다 고정 시드 |

- **나비효과 경로**: ① 시간 지연이 뒤 노드로 밀림 ② 노드·대화가 바꾼 변수를 다른 NPC 트리거가 감시
- **제약**: 결과에 영향을 주는 것은 **이벤트로 정의된 행동뿐**. 물리 접촉(몸으로 길 막기 등)을 반영하려면 이벤트로 만든다.

### 4.5 조건식 — 한 칸에 식 ✅
분기 노드·트리거 등 모든 조건은 **한 칸에 식으로** 적는다. Godot 내장 `Expression` 클래스로 계산, 파이썬이 사전 검사.

**쓸 수 있는 값**

| 종류 | 표기 | 예 |
|---|---|---|
| 그날 변수 | `변수명` | `ned_knocked_out` (4.18) |
| 스탯·관계 | `id.스탯` / `rel(a, b, 종류)` | `bruce.anger`, `rel(rita, phil, love)` (4.17) |
| 현재 시각 | `time` | `time >= 08:30` |
| 루프 횟수 | `loop` | `loop >= 4` |
| NPC·플레이어·이벤트 상태 | `id.속성` | `rita.place`, `ned.node`, `phil.place` (아래 상태값 표) |
| 기억 (루프 넘어 유지) | `mem.키` | `mem.nancy_info` |
| 장소 문 상태 | `장소id.state` | `restaurant.state == locked` (3.1) |
| 조절 상수 | `cfg.이름` | `self.aggression >= cfg.fight_min` — 읽기만 (1.5 CF2) |
| 지난 루프 결과 | `end.값` | `end.reason == died`, `end.drunk >= cfg.drunk_heavy_min` (4.17) |
| 자기 자신 | `self` | `self.anger`, `self.fail` — 루틴의 주인 / `stat_mod`의 판정 대상 / 아이템을 쓴 사람 |
| 행동 대상 | `target` | `target == radio` — 플레이어 행동·대사 효과의 대상 (아래 "`target`과 id 비교") |

**상태값 ✅** — 모두 **분 시작 상태** 기준 (4.12 TR13: 다른 대상의 변화는 1분 뒤에 보임)

| 대상 | 값 | 의미 |
|---|---|---|
| NPC | `.place` | 현재 장소. 이동 중이면 출발지·도착지 모두 참 |
| | `.node` | 현재 행이 속한 `label` 구간 (위로 가장 가까운 `label`, 없으면 빈 값). 처리 구간이면 `on_…` |
| | `.moving` | 장소 사이 이동 중 (spot 이동은 제외) |
| | `.talking` | 대화 중 (NPC끼리 `talk` 또는 플레이어와) |
| | `.action` | 지금 하는 행동 (예: `bruce.action == stay`) |
| | `.joined` | 참여 중인 공동 구간의 주관자 id, 없으면 빈 값 |
| | `.shown` | 등장 중. `hide`면 거짓 → 만남·`near`·`met` 판정에서 제외 |
| | `.fighting` | 전투 중인 상대 id, 아니면 빈 값 (5.2) |
| | `.sleeping` | 자는 중 (`sleep` 행동, 6.1 SL1) |
| | `.fail` `.fail_node` `.fail_time` `.fail_who` | 실패 정보 (4.9) |
| 플레이어 | `phil.place` `phil.moving` `phil.talking` `phil.fighting` `phil.sleeping` | `.node` `.fail` `.action` `.joined`는 없음 (쓰면 오류) |
| 이벤트 | `.place` `.node` `.moving` `.fail` 계열 `.active` | 4.10 ET5 |
| 장소 | `.state` | `open` / `locked` / `sealed` (3.1) |
| 보관함 | `.state` | `open` / `locked` (5.4 BX2) |

- 넣지 않음: `.spot`(표현 정보, SP1) / `.reacting`(`.node`가 `on_`인지로 충분) / `.dest`(필요해지면 추가) / 소지품(아이템 시스템에서)
- 스탯은 읽으면 **최종값**(기본값 + 장착 + 상태 보정, 5.2 CB4)
- 상태값 이름은 **예약어** → 변수 이름에 `.` 금지 (파이썬 검사)

**연산자**: `==` `!=` `>` `>=` `<` `<=` / `&&` `||` `!` / `( )`

**함수**

| 함수 | 의미 |
|---|---|
| `met(a, b)` | 오늘 a와 b가 만났는가 |
| `near(a, b)` | 지금 같은 장소(이동 중이면 같은 길)에 있는가 |
| `talked(대화 id)` | 오늘 그 대화를 했는가 — `->end`·`->fail`·`->back` **어느 끝이든 참** (`->fail`로 끝나도 "했다"는 기록은 남음). **트리거로 끊긴 대화는 거짓** (효과도 적용 안 함, 7.3 DC2). 성공·실패를 가르려면 노드 `fail` 칸·`self.fail` (4.9) 또는 `chose()`·대화가 켜는 변수 |
| `chose(대화 id, 선택지)` | 그 대화에서 그 선택지를 골랐는가 |
| `acted(행동, 대상)` / `acted(행동)` | 필이 그 행동을 했는가 — 일어난 **다음 1분 동안만** 참. 대상 생략 = 누구에게든 (5.1 PA3) |
| `fighting(a)` | a가 전투 중인가 (5.2 CB9) |
| `tie(a, b)` | a 입장에서 본 b와의 관계 종류 (`spouse`·`parent` …, 4.17 TI1~TI6), 없으면 빈 값 |
| `saw(a, 행동)` / `saw(a, 행동, 대상)` | **오늘** a가 필의 그 행동을 봤는가 (루프마다 초기화, 5.5 WT8) |
| `asleep(a)` | a가 자는 중인가 (필·NPC 모두, 6.1 SL9) |
| `has(a, 아이템)` / `has(a, 아이템, n)` | a(인물·장소·보관함)가 그 아이템을 가졌는가 / n개 이상 가졌는가 (5.4) |
| `key(a, 장소)` | a가 그 장소·보관함을 여는 열쇠(`item.csv` `key_for`)를 가졌는가 (3.1 KY4·KY7) |
| `equipped(a, 아이템)` | a가 그 아이템을 장착 중인가 (5.4 IA8) |
| `gifted(아이템, 대상)` | 필이 그 아이템을 대상에게 선물했는가 — 다음 1분 동안만 참 (5.4 PI5) |
| `ever_talked(대화 id)` | **지금까지 어느 루프에서든** 그 대화를 했는가 (6.2 LP3) |
| `ever_chose(대화 id, 선택지)` | 지금까지 어느 루프에서든 그 선택지를 골랐는가 (6.2 LP3) |
| `ends(reason)` | 지금까지 그 방식으로 끝난 루프 수 (예: `ends(suicide) >= 3`, 6.2 LP4) |
| `count(조건, 조건, …)` | 참인 조건의 개수 (예: `count(mem.ned_fired && near(ned, phil), mem.lucy_dream && near(lucy, phil)) >= cfg.loop_proof_min` — plan 8.3 루프 증명) |

**행동 이름** (`acted()`·`saw()`의 행동 칸, 예약어 — 변수 이름으로 못 씀)
- `player_action.csv`의 id 전부 (`punch`·`radio_off`·`examine_safe` …)
- **내장 행동**: `trade`(거래) · `trade_closed`(영업 외 협상 실패, SH14) · `steal`(훔치기) · `steal_caught`(훔치다 들킴, ST8) · `slip`(몰래 넣기) · `box_take`·`box_put`(보관함에서 꺼내기·넣기) · `eavesdrop`(엿듣다 들킴, 7.2 OH8) · `drop`(필이 아이템을 바닥에 내려놓음, 대상 = 아이템 id — 예: `acted(drop, rookie_card)` 프랭크 카드 트리거)

**예시**
```
ned_knocked_out == true
time >= 08:30 && rita.place == town_square
loop >= 4 && !talked(tk015_morning)
near(bruce, tommy) && time < 09:00
chose(tk003_lunch, b) || mem.rita_likes_poem
```

**규칙**
- 빈 칸 = 항상 참
- 시각은 `HH:MM`, 장소·캐릭터는 `id` 그대로 (따옴표 없음)
- 파이썬 검사: 정의되지 않은 변수, 없는 `id`, 괄호 짝 → 오류 시 저장 안 함
- 식이 너무 길면 앞 노드에서 변수로 계산해 두고 그 변수만 적는다
- **예약어**: enum 값(문 상태 `open`·`locked`·`sealed`, 실패 코드, `end.reason` 값, `tie` 종류, `mode` 값 등)·상태값·함수·**행동 이름**(`action.csv` 행동 · `player_action.csv` id · 내장 행동 `trade`·`steal` 등)·`true`/`false`는 **id·변수 이름과 루틴 `label`·트리거 `id`로 쓸 수 없음** (`label`은 `x.node == 라벨`로 조건 오른쪽에 오므로, 2026-12-17) → `==` 오른쪽이 enum 값인지 id인지 항상 구분됨 (파이썬 오류)

**`target`과 id 비교** ✅
- `target` = 플레이어 행동·대사 효과의 **대상 id** (`player_action`의 `cond`·`effect`·`journal`, 대사 `effect`)
- 특정 대상만: `target == radio`, `target == nancy || target == fred` — `phil.place == park`·`phil.fighting == bruce`와 같은 **id 비교** (새 문법 아님)
- `==`·`!=` 오른쪽의 id = 1.3 전역 id (인물·장소·아이템·보관함 등)
- 파이썬 검사: 없는 id → 오류 / id와 같은 이름의 변수 → 오류 / `target` 칸 종류와 비교 id 종류가 다름 (`target` = `place`인데 `target == nancy`) → 경고

### 4.6 노드 식별 — `label` ✅
- 노드마다 이름을 붙이지 않는다. **점프 도착점(구간 시작)에만 `label`**을 붙이고 나머지는 빈칸.
- 기본 흐름은 **행 순서**. `next`/`else`/트리거는 `label`만 가리킨다 (행 번호로 점프 금지).
- 행 번호는 **파이썬이 자동으로 부여** (디버그·오류 위치 표시용).
- 파이썬 검사: 가리키는 `label`이 있는지, 파일 안 `label` 중복, 아무도 가리키지 않는 `label`(경고).

```
label      | start | action     | target          | duration | cond                      | next  | else
           | 06:50 | move       | lodg_front      |          |                           |       |
           |       | wait_until |                 | 30       | phil.place == lodg_front  |       | leave
           |       | interrupt  | phil            |          |                           |       |
leave      |       | move       | house_ned_front |          |                           |       |
           |       | move       | house_ned       |          |                           |       |
           |       | end        |                 |          |                           |       |
on_knocked |       | stay       |                 | 60       |                           | leave |       ← 트리거가 보내는 처리 구간 (4.12 TR2)
```

### 4.7 노드 시간 — `start` / `duration` / `end` ✅
4.2의 단일 `time`을 세 컬럼으로 나눈다.

| 컬럼 | 값이 있을 때 | 비어 있을 때 |
|---|---|---|
| `start` | 그 시각까지 대기 후 시작. **반드시 그 시각까지 시작되어야 함** (허용 범위 없음) | 앞 노드 종료 즉시 시작 |
| `duration` | 그 시간(분)만큼 실행 | `end` 기준 |
| `end` | `duration` 있음 → **마감** (넘으면 실패) / `duration` 없음 → **종료 시각** | 행동 고유 시간 (이동 시간, 대화 길이, 상태·흐름 노드 0분) |

- `!09:00` = **강제 시작**: 그 시각에 앞 노드를 끊고 시작. 끊긴 앞 노드는 실패가 아니라 **중단** (fail로 가지 않음)
  - "앞 노드" = **지금 실행 중인 노드**. NPC가 늦어 여러 행 위에 있어도 그 사이 행을 건너뛰고 `!` 노드로 감. 처리 구간과의 충돌은 4.12 TR11
- 표기: 시각 `HH:MM` (자정 넘으면 `25:30`처럼 계속), 지속 시간은 분 단위 정수
- 시작 전 대기 시간은 **앞 노드의 연장**으로 본다 (앞 노드의 동작·대화 유지)

### 4.8 노드 결과 — `next` / `else` / `fail` ✅

| 컬럼 | 언제 | 비어 있으면 |
|---|---|---|
| `next` | 정상 종료 (성공) | 다음 행 |
| `else` | `cond` 거짓 (시도하지 않음) | 다음 행 |
| `fail` | 시도했으나 실패 (대화가 `->fail`로 끝남 = FD1 포함 — 이때도 `talked()`는 참, 4.5) | 다음 행 |

**실패 규칙** (필요할 때 추가·수정)

| # | 실패 조건 |
|---|---|
| FT1 | 도달 시 이미 `start`가 지남 |
| FT2 | 도달 시 이미 `end`가 지남 |
| FT3 | 현재 + `duration`이 `end`를 넘음 (진행 중 대화 등으로 넘어도 실패) |
| FT4 | 이동 도착 예정이 `end`를 넘음 |
| FA1 | 지금 장소가 `sealed` → 출발 못 함 / 가는 길에 **들어갈 장소**(목적지 포함)가 그때 `locked`·`sealed` → 그 앞에서 멈추고 실패 (이동 행동 = `action.csv` `base_time` `travel`). 열쇠 소지자는 통과 (3.1 KY1·KY2). **들어갈 때 판정**하므로 출발할 때 잠겨 있어도 도착 전에 열리면 들어감 (2026-12-18) |
| FA2 | 대상이 같은 장소에 없음 (`talk`, `interrupt`, `escort`) |
| FA3 | 대상이 다른 대화 중 (`talk`, `interrupt`) |
| FA4 | 플레이어가 시간 안에 따르지 않음 (`command`, `escort`) — `command`는 필이 마감 안에 시킨 곳으로 **출발**하면 성공(도착은 기다리지 않음) · `escort`는 함께 도착하면 성공 (2026-12-18) |
| FA5 | 기다리던 조건이 시간 안에 참이 되지 않음 (`wait_until`) |
| FA6 | 열쇠 없음 (`lock`, `unlock`, `seal`) |
| FA7 | 잠금 대상이 **현재 장소 또는 바로 붙은 장소**(`parent`↔자식)가 아님 (`lock`, `unlock`, `seal`) |
| FD1 | 연결된 대화가 실패를 출력 |
| FD2 | 엿듣는 필을 대화 참여자가 알아챔 (`overhear_id`가 있는 노드, 7.2 OH7) |

- 실패가 아닌 것: 트리거로 끊김, `!` 강제 시작으로 중단, `duration` 없는 노드가 `end`에 끝남

**판정 순서**
```
1. cond 검사            → 거짓이면 else
2. 시간 사전 검사 FT1~FT4  → fail
3. start까지 대기
4. 행동 사전 검사 FA1~FA7  → fail
5. 실행 (진행 중 end 초과 FT3 / 대화 실패 FD1 / 엿듣기 들킴 FD2 → fail)
6. 정상 종료            → next
```

- 무한 반복 방지: 파이썬이 0분 고리 경고, 실행 중 같은 시각에 `zero_loop_max`회 이상 반복되면 강제 정지

### 4.9 실패 이유 — `fail` ✅

**저장**
- NPC마다 실패 정보를 하나씩 가진다.

| 값 | 내용 |
|---|---|
| `fail` | 실패 코드 |
| `fail_node` | 실패한 `label` 구간 |
| `fail_time` | 실패 시각 |
| `fail_who` | 실패 원인이 된 인물 (예: 공동 구간에서 빠진 필수 참여자) |

- 자기 루틴에서는 `self.fail`, 다른 NPC 루틴에서는 `ned.fail`로 읽는다 → 다른 NPC의 실패에도 반응 가능 (나비효과 경로)

**실패 코드**

| 코드 | 규칙 |
|---|---|
| `late` | FT1 시작 시각 지남 |
| `expired` | FT2 끝 시각 지남 |
| `overtime` | FT3·FT4 마감 초과 |
| `locked` | FA1 잠김 |
| `absent` | FA2 대상 없음 |
| `busy` | FA3 대상 대화 중 |
| `refused` | FA4 플레이어 불응 |
| `timeout` | FA5 대기 시간 초과 |
| `far` | FA7 잠금 대상이 현재 장소·바로 붙은 장소가 아님 |
| `cancelled` | 공동 구간 취소 (주관자 실패·끊김, 4.10 GC2) |
| `no_key` | FA6 열쇠 없음 |
| `lost` | 전투에서 짐 (5.2 CB6) |
| `fled` | 전투 상대가 도망 (5.2 CB6) |
| `no_item` | 아이템을 가지고 있지 않거나 거기에 없음 (5.4 IA2) |
| `full` | 보관함 `capacity` 초과 (5.4 IA2) |
| `occupied` | `sleep`의 침대에 다른 NPC가 자고 있음 (6.1 BD5) |
| `overheard` | FD2 엿듣는 필을 알아채 대화가 끊김 (7.2 OH7) |
| 대화 실패 코드 | FD1 — 대화 CSV에서 정의 (예: `dlg_rejected`) |

- 파이썬이 조건식의 실패 코드를 목록과 대조 (오타 방지)

**유효 범위**

| 시점 | 처리 |
|---|---|
| 다음 실패 | 새 이유로 덮어씀 |
| 실제 행동 노드 성공 (`move`, `talk`, 머무는 행동 등 시간이 드는 노드) | 지움 |
| 상태·흐름 노드 (`set`, `branch`, `goto`) | 지우지 않음 → `fail` 점프 후 분기 노드 여러 개로 이유 검사 가능 |
| 루프 변경 | 초기화 |
| 세이브 | 함께 저장 |

- 실패 사실을 오래 기억해야 하면 `set` 노드로 그날 변수에 따로 남긴다 (예: `ned_missed_lunch = true`)

```
label     | action | cond                 | next
...       | move   |                      |          ← 실패 → fail: why
why       | branch | self.fail == locked  | knock
          | branch | self.fail == late    | give_up
```

### 4.10 공동 행동 ✅
두 명 이상이 함께하는 행동은 성격에 따라 작성 방법을 나눈다.

| 유형 | 성격 | 예 | 작성 방법 |
|---|---|---|---|
| 1. 동시 존재 | 같은 곳에 있을 뿐, 서로 영향 없음 | 점심시간 같은 식당의 루시와 클레어 | **각자 자기 시트에 따로** 작성. 한 명이 늦어도 다른 한 명은 무관 |
| 2. 함께 해야 성립 | 둘이 함께여야 의미가 있음 | 프레드·데비 아침 식사, 브루스·프랭크 현금 수송, NPC끼리 대화 | **주관자 + 참여자** |
| 3. 큰 이벤트 | 여러 명이 참여 | 마못 행사, 저녁 파티(총각 경매 포함), 결혼식 (plan.md 4.5) | **이벤트 시트**가 주관자, 각 NPC는 참여자 |

**주관자 + 참여자 (유형 2·3 공통)**
- **주관자**만 실제 행동(행동·대화·시간)을 쓴다 → 공동 행동 내용은 한 곳에만 있어 어긋나지 않는다.
- **참여자**는 `join` 한 줄만 쓴다 (`target` = 주관자).

**공동 구간 — `gather` / `release` ✅**
- 공동 행동은 여러 노드로 이어지므로, 주관자 시트에 **공동 구간의 시작(`gather`)과 끝(`release`)** 을 표시한다.
- 공동 구간 = **참여자 목록**. `gather`는 더하기, `release`는 빼기.

| 작성 | 의미 |
|---|---|
| `gather` `bruce\|tommy` | 여러 명을 한 번에 모음 (`\|` 구분) |
| `gather` `bruce\|tommy?` | `?` = **선택 참여자** (없어도 시작). 표시 없음 = **필수** (없으면 `absent` 실패) |
| `gather` (구간 안에서 다시) | 참여자 **추가** (예: 식사 중 클레어 합류) |
| `release` `tommy` | 그 사람만 해산 → 자기 시트의 `join` 다음 행으로 |
| `release` (대상 비움) | 남은 사람 모두 해산, 공동 구간 종료 |

```
마리아 시트 (주관자)
action  | target       | duration | end
gather  | bruce|tommy  |          | 07:35    ← end = 필수 참여자 최대 대기
stay    |              | 30       |          ← 셋이 아침 식사
release | tommy        |          |          ← 토미만 먼저 학교로
talk    | bruce        | 15       |          ← 부부만 대화
release |              |          |          ← 모두 해산

토미 시트 (참여자)
action | target | end
join   | maria  | 07:40                     ← 짝지어진 gather~release 동안 마리아를 따름
```

**규칙**
- **짝 맞추기**: `join`은 주관자의 "다음 `gather` 중 나를 대상으로 하는 것"에 자동으로 짝지어진다. 헷갈릴 때만 `param`에 공동 구간 이름
- **참여자의 동작**: 주관자가 `gather`할 때까지 대기 → 해산될 때까지 주관자를 따름 (위치·시간·대화) → 자기 시트의 다음 행으로
- **`gather`의 대기**: `end` = 필수 참여자를 기다리는 최대 시각. 비어 있으면 기다리지 않고 바로 판정
- **실패**
  - 주관자: 필수 참여자 없음 → `absent` (누가 없는지는 `fail_who`, 4.9)
  - 참여자: `end`까지 짝지어진 `gather`가 없음 → `timeout`
- **중첩 금지**: 한 주관자는 공동 구간을 **하나만** 연다 (구간 안의 `gather`는 추가로만 해석)
- **동시 참여 금지**: 한 참여자는 한 번에 **하나의 공동 구간**에만 들어간다

**시작 — 모이기 ✅**

| # | 규칙 |
|---|---|
| GB1 | 참여자는 **자기 시트의 `move`로 미리 와서** `join` (자동 이동 없음 → 참여자 시트만 봐도 동선이 보임) |
| GB2 | "모였다" = 참여자가 **주관자와 같은 장소에서 `join` 노드로 대기 중**. 이동 중이면 아직 아님 (`gather`의 `end`까지 기다림) |
| GB3 | 같은 장소에서 다른 행동 중이면 인정하지 않음 (끌어오지 않음) → `busy` / 그 장소에 없으면 → `absent` (`fail_who`에 기록) |
| GB4 | 공동 구간이 열려 있는 동안 **선택 참여자는 늦게 합류 가능** (같은 장소에서 `join`하면 그 시점부터 따름) |
| GB5 | 늦은 합류는 **주관자가 지금 있는 장소**에서만. 이미 떠났으면 참여자는 `join`의 `end`에서 `timeout` |
| GB6 | `gather`도 `start`/`end` 사용 (4.7·4.8 규칙 그대로). 예: `start 07:30`, `end 07:35` → 그 사이 필수 참여자 대기, 미달 시 실패 |
| GB7 | 모이기 전 `join`으로 기다리던 참여자가 트리거 등으로 자리를 뜨면 그냥 "그 자리에 없음" → 필수면 주관자가 `end`에 `absent`(GB3) · 선택이면 영향 없음. 돌아와 다시 `join`하면 다시 기다림 |

- 나비효과 예: 플레이어가 토미를 붙잡음 → 토미는 선택 참여자라 마리아·브루스는 그대로 식사 / 브루스를 붙잡음 → 필수 참여자 없음 → 마리아 `absent` 실패

**진행 중 ✅**

| # | 규칙 |
|---|---|
| GC1 | 참여자가 중간에 빠짐 (트리거·플레이어 개입 등): **필수** → 주관자 `absent` 실패 (`fail_who`에 기록) / **선택** → 그대로 진행. 다시 합류는 GB4 규칙 |
| GC2 | 주관자가 끊김 (트리거 `jump` 등): 공동 구간 **취소** → 모든 참여자 `fail`, 실패 코드 **`cancelled`**. 주관자 실패 이유는 `maria.fail`로 읽음. 주관자의 `call`은 취소가 아니라 **일시 정지** (4.12 TR12) |
| GC3 | 참여자의 트리거는 공동 구간 중에도 동작 → 발동하면 빠짐 (GC1 적용). 빠지면 안 되는 구간은 노드의 끊김 설정으로 막음 (4.12 TR8) |
| GC4 | 플레이어가 누구에게 말을 걸든 **주관자가 지금 실행 중인 노드**의 `talk_id`/`overhear_id` 실행 (대화는 한 곳에서 관리). 대화가 없으면 말걸기 불가 → 거절 bark (7.6 PT1) |
| GC5 | 효과 적용 시점: 주관자의 **각 노드가 끝날 때** (7.3 DC1과 같음). 공동 구간 전체 종료를 기다리지 않음 |
| GC6 | 구간 안의 `move`: 참여자도 **같은 경로로 함께 이동**, 이동 시간은 주관자 기준. 3D는 주관자 주변 줄지어 걷기 연출. 목적지가 잠겼으면 주관자 `locked` 실패 → GC2로 구간 취소 |

**끝 ✅**

| # | 규칙 |
|---|---|
| GD1 | 정상 해산(`release`) → 참여자는 `join`의 `next` / 주관자 실패·취소 → 참여자는 `join`의 `fail` (`cancelled`) |
| GD2 | 참여자가 `gather`를 기다리는 동안은 **`join` 노드 자신의** `talk_id`/`overhear_id` 사용 (예: 기다리며 혼잣말) |
| GD3 | **모이기 실패**: 주관자의 `gather`가 실패하면(`absent` 등 — 구간이 열리지 않음) 그때 `join`으로 기다리던 참여자는 **모두 바로 `join`의 `fail`, 실패 코드 `cancelled`** (자기 `join`의 `end`까지 기다리지 않음). 이유는 주관자 쪽에서 읽음 (`ceremony.fail`, ET7-4와 같음). 예: 마못이 안 와 행사 `ruined` → 기다리던 아서·리타는 바로 행사 망친 날 분기 / 데비가 안 와 결혼식 취소 → 프레드·사무엘 바로 실패 분기 (2026-12-16) |
| GD4 | **열리지 않은 구간의 `release`**는 아무 일도 하지 않음 (참여자는 GD3으로 이미 끝남) → 파이썬 경고 |

**이벤트 시트 (유형 3) ✅**
- 이벤트(예: 마못 행사)를 하나의 진행자로 보고 루틴 시트를 준다 → 유형 2와 같은 구조 재사용
- 진행 순서·조건(예: "아서와 마못이 있으면 시작, 플레이어가 있으면 방송")은 이벤트 시트에 작성
- 이벤트 시트에서 `gather`/`release`, 각 NPC는 자기 시트에 `join` 이벤트만 작성

**언제 이벤트를 쓰나**

| 상황 | 주관자 | 이유 |
|---|---|---|
| 누가 빠져도 **계속돼야 함** | 이벤트 | 사람이 주관하면 그 사람의 실패 = 전체 취소 (GC2) |
| 진행하는 **한 사람이 없음** (파티, 경매, 축제) | 이벤트 | 내용을 누구 시트에 쓸지 애매함 |
| 그 사람이 빠지면 **끝나는 게 맞음** (아침 식사, 현금 수송) | NPC | 이벤트 불필요 |

- 예: 마못 행사를 아서가 주관하면 아서가 끌려나갈 때 행사 전체가 취소됨 → 이벤트가 주관하면 아서는 선택 참여자일 뿐, 행사는 계속되고 분기만 바뀜 (`branch cond: arthur.place == town_square`)

**이벤트 테이블 — `event.csv` 별도 ✅**
- 이벤트는 `character.csv`에 넣지 않고 **`event.csv`로 따로** 정의한다.
- plan.md 8·9장의 사건 id는 이벤트가 아니다 (이야기 정리용 이름표, 전역 id 아님). `event.csv`에는 위 표에서 "이벤트"로 정한 큰 행사만 넣고, 행사마다 루틴 시트 `event_{nnn}` (ET1).

**ET1. 루틴 시트 번호 — 테이블마다 따로 ✅**
- `sheet_num`은 **같은 테이블 안에서만 고유** (캐릭터 3번과 이벤트 3번이 함께 있을 수 있음)

| # | 규칙 |
|---|---|
| ET1-1 | 루틴 시트 이름에 **종류 접두사**: `npc_003`, `event_003` (번호는 세 자리, 1.6 / 뒤에 id를 붙여도 됨: `npc_003_rita`, `event_003_ceremony`) |
| ET1-2 | 파이썬은 **접두사로만** 테이블을 판단. 접두사 없는 시트는 오류 |
| ET1-3 | 파이썬 검증: 표의 `sheet_num`마다 같은 종류의 시트가 **정확히 하나**. 짝 없는 시트 / 시트 없는 행 = 오류. 단 `kind` = `player`(필)는 루틴 시트 없음 |
| ET1-4 | 런타임 JSON·로그·세이브에는 번호 대신 **`id`** 기록 (예: `ceremony, row 12, fail: absent`) |
| ET1-5 | 같은 테이블 안 `sheet_num` 고유 (기존 규칙 유지) |

**ET2. id 이름 공간 — 전체 고유 ✅**
- 루틴에서는 지금처럼 `id`만 쓴다 (`join ceremony`, `ceremony.place`). 종류 접두사 불필요

| # | 규칙 |
|---|---|
| ET2-1 | `character.csv`·`event.csv`를 통틀어 `id` 고유. 중복 = 파이썬 검증 오류 |
| ET2-2 | `join`의 대상 종류 `leader` = **캐릭터 또는 이벤트**. 두 표에 없으면 오류 |
| ET2-3 | 캐릭터만 받는 대상 종류(`character`, `characters`)에 이벤트 id = 오류 (예: `talk ceremony`, `gather ceremony`) |
| ET2-4 | 장소 id(`place.csv`)와도 겹치지 않게 검사 (예: 이벤트 `party` ↔ 장소 `party` 금지) |

**ET3. `event.csv` 컬럼 ✅**

| 키 | 타입 | 설명 |
|---|---|---|
| `num` | int | 순번 |
| `id` | string | 고유 키 (ET2) |
| `name` | string | 이벤트 이름 |
| `place` | ref:place | **시작 장소** (루프 시작 시 이벤트가 있는 곳) |
| `sheet_num` | int | 루틴 문서 번호. 시트 이름 `event_{nnn}` (ET1) |
| `name_eng` | string | 이벤트 이름 영문 |
| `_note` | 메모 | 특이사항 |

```
num,id,name,place,sheet_num,name_eng,_note
0,ceremony,마못 행사,town_square,1,Groundhog Ceremony,아침 마못 예언 행사 / 방송
```
- 파일: `csv_edited/event.csv`

- 장소 컬럼은 `home`이 아닌 **`place`** (열리는 곳). 실행기는 `home`과 똑같이 "루프 시작 위치"로 읽음
- 시작 시각 컬럼 없음 → 루프 시작부터 실행, 시작 시각은 **첫 노드의 `start`** (NPC와 같은 규칙)
- 특정 루프 전용 컬럼 없음 → 시트 안에서 `branch cond: loop >= 4`
- `kind` 컬럼 없음 → 분류별 규칙이 생기면 그때 추가
- 열리지 않는 루프 → 시트에서 바로 `end` (몸체가 없어 3D에 남는 것 없음)

**ET4. 이벤트가 쓸 수 있는 행동 — `user` / `actor` ✅**
- 이벤트는 몸체가 없다 → 몸이 필요한 행동은 금지. `action.csv`의 **`user`** 컬럼(`npc` / `both`)으로 정의, 파이썬이 검사

| `user` | 뜻 | 예 |
|---|---|---|
| `both` | NPC·이벤트 모두 | `gather` `release` `stay` `wait_until` `move`(행사장 이동, GC6) `set` `branch` `lock` `bark` `interrupt` `command` … |
| `npc` | NPC만 (몸이 필요한 행동) | `talk` `seek` `follow` `escort` `join`(ET9) `show` `hide` `sleep` `fight` 아이템 행동 … |
| `event` | 이벤트만 | (지금은 없음) |

- 행동별 값은 `action.csv`의 `user` 컬럼이 기준

- 이벤트 안의 대화는 `talk` 대신 **`stay` + `talk_id`/`overhear_id`** (화자는 대화 테이블에서)

**수행자 — `actor` 노드 컬럼**
- 이벤트가 "시키고", `actor`가 화면에서 "수행"한다. 수행자를 시트에 **명시** (대화 화자로 추측하지 않음)

```
event_001 (ceremony)
label   | action  | actor  | target              | param     | duration | end   | overhear_id   | talk_id          | fail
        | gather  |        | arthur?|rita?|marmot |           |          | 07:00 |               |                  |
        | stay    | arthur |                     |           | 20       |       | ove001_speech |                  |
        | command | rita   | phil                | town_square |          | 07:30 |               | tke001_call_phil | no_cast
```

| # | 규칙 |
|---|---|
| ET4-1 | `actor`는 **이벤트 시트에서만** 사용. NPC 시트에서 쓰면 오류 (항상 자기 자신) |
| ET4-2 | 이벤트 시트의 `interrupt`·`command`·`bark`는 `actor` **필수** (`action.csv`의 `actor` = `required`) |
| ET4-3 | `stay`·`wait_until`의 `actor`는 선택 (`optional`) — 장면의 중심 인물 연출 정보, 로직 판정에 안 씀 |
| ET4-4 | 실행 순간 `actor`가 **이벤트 참여자로 같은 장소에** 있어야 함. 없으면 `absent` (`fail_who`에 기록) |
| ET4-5 | 파이썬 검증: `actor`가 그 이벤트의 `gather` 대상에 있는지. 없으면 오류 |
| ET4-6 | `talk_id`는 내용만 담당. 수행자 ≠ 대화 화자여도 됨 (`actor`가 화자에 없으면 경고만) |

- 나비효과 예: 플레이어가 리타를 붙잡음 → 07:20 `command`의 `actor` 리타가 광장에 없음 → `absent` → `no_cast` (방송 없이 행사 진행)

**ET5. 이벤트 상태값·조건식 ✅**

| 값 | NPC | 이벤트 | 설명 |
|---|---|---|---|
| `.place` | ✅ | ✅ | 현재 장소 (이벤트: `event.csv`의 `place`에서 시작, `move`로 바뀜) |
| `.node` | ✅ | ✅ | 현재 `label` 구간 |
| `.moving` | ✅ | ✅ | 이동 중 (이벤트: 행사장 이동 중) |
| `.fail` 계열 | ✅ | ✅ | 실패 정보 (ET7) |
| `.talking` | ✅ | ❌ | NPC 전용 |
| **`.active`** | ❌ | ✅ | **공동 구간이 열려 있는 동안 참** (`gather` ~ 마지막 `release`) |

```
루시 시트
action | cond            | next
branch | ceremony.active | idle      ← 행사 중이면 손님 없음
```

| # | 규칙 |
|---|---|
| ET5-1 | 이벤트는 `.place` `.node` `.moving` `.fail` 계열 + **`.active`** |
| ET5-2 | `.active`는 이벤트 전용 — NPC에 쓰면 파이썬 오류 |
| ET5-3 | `.talking`은 NPC 전용 — 이벤트에 쓰면 파이썬 오류 |
| ET5-4 | `near(phil, ceremony)` / `met(rita, ceremony)` = **이벤트의 현재 장소** 기준 판정 |
| ET5-5 | 이벤트가 `end`로 끝나면 `.active = false`, `.place`는 마지막 장소 유지 |

- `.node`로도 판단은 되지만 이벤트 내부 구조가 바뀌면 다른 시트도 고쳐야 함 → `.active`로 분리

**ET6. 이벤트와 잠금 ✅**

| # | 규칙 |
|---|---|
| ET6-1 | 문 여닫기는 원칙적으로 **NPC 자기 시트**에서 — 행사 전은 `join` 앞, 행사 후는 `join` 뒤 (GD1로 해산 후 바로 다음 행) |
| ET6-2 | **행사 도중**에만 이벤트 시트에 `lock`/`unlock`/`seal` + `actor` → actor가 같은 장소에 없으면 `absent`, **actor의 열쇠**가 없으면 `no_key` |
| ET6-3 | `actor`를 비우면 열쇠 검사 없음 = **세계 차원의 잠금** (예: 폭설·행사 같은 마을 차원의 사정으로 장소를 막음). 파이썬 경고 |
| ET6-4 | 장소 권한 = 열쇠 아이템 소지 (3.1) |

```
event_002 (party)
action | actor | target     | fail
seal   | samuel | church_hall | no_lock    ← 파티 중 아무도 못 드나듦. 사무엘이 없거나 열쇠가 없으면 no_lock
```
- 나비효과 예: 플레이어가 사무엘의 열쇠를 훔침 → 사무엘 시트 `unlock church_hall` = `no_key` → 파티 이벤트 `move church_hall` = `locked` → 파티 취소 (참여자 `cancelled`)

**ET7. 이벤트 실패 정보 ✅**

| # | 규칙 |
|---|---|
| ET7-1 | 이벤트도 `fail`, `fail_node`, `fail_time`, `fail_who`를 가짐 (예: `ceremony.fail == absent`, `ceremony.fail_who == arthur`) |
| ET7-2 | 유효 범위는 4.9와 같음 (덮어씀 / 실제 행동 성공 시 지움 / 루프 변경 시 초기화 / 세이브 저장) |
| ET7-3 | `actor`가 원인인 실패 → `fail_who` = actor |
| ET7-4 | 이벤트 실패·취소 → 참여자는 `cancelled`, 이유는 이벤트 쪽에 남음 (예: 네드 `branch cond: party.fail == locked`) |
| ET7-5 | 이벤트가 `end`로 끝난 뒤에도 실패 정보는 남아 읽을 수 있음 (규칙은 ET7-2와 같음 — 끝난 이벤트는 더 행동하지 않으므로 마지막 실패가 루프 끝까지 유지) |

- 오래 기억해야 할 결과는 `set`으로 변수에 남김 (예: `ceremony_ruined = true`)

**ET8. 플레이어의 이벤트 참여 ✅**
- 필은 참여자 목록에 넣지 않는다 → 이벤트 시트가 **`near(phil, ceremony)`** 로 판단해 분기
- 필이 꼭 와야 하는 장면은 `actor` + `command`/`interrupt` (ET4)

**ET9. 이벤트 안의 세부 행동 ✅**
- 이벤트 안의 세부 행동은 **이벤트 시트에 직접** 작성 (큰 이벤트 하나 = 주관자 하나)
- 이벤트 참여 중 다시 `join` / 이벤트 안에 이벤트 금지 (동시 참여 금지 규칙)

**GT. NPC끼리의 짧은 인사·대화 ✅**

| 단계 | 예 | 방법 | 상대 루틴 영향 |
|---|---|---|---|
| 스침 | "안녕, 네드!" | **`bark`** (노드 또는 `bark` 트리거) | 없음 |
| 짧은 대화 | 문 앞 5분 수다 | **공동 구간 밖 `talk` = 한 노드짜리 공동 구간** (상대 `join`) | 있음 |
| 긴 공동 행동 | 식사하며 대화 | `gather` ~ `release` | 있음 |

| # | 규칙 |
|---|---|
| GT1 | 상대 루틴에 영향 없는 인사 = **`bark`**, 상대 시트 수정 없음 |
| GT2 | 언제 만날지 모르는 인사 = **`bark` 트리거** (`near` + `always` + `cooldown`, 4.12) |
| GT3 | 공동 구간 밖 `talk` = **자동 `gather` → 대화 → 자동 `release`**. 상대는 `join` 필수, GB·GC·GD 규칙 그대로 |
| GT4 | 공동 구간 안 `talk` = 그 구간의 참여자가 대상 |
| GT5 | 파이썬 검증: 공동 구간 밖 `talk`의 상대 시트에 짝 `join`이 없으면 오류 (없으면 GB3 `busy`로 절대 성립 안 함) |

```
마리아 시트                                   브루스 시트
talk | bruce | 5 | end 07:50 | ov016_bruce_early    move | piano_acad_front
  = gather bruce → 대화 5분 → release               join | maria | end 07:55
                                                   move | restaurant
```
- 브루스가 안 옴 → 마리아 `absent` / 브루스 늦게 도착 → `timeout` (GB5·GB6)
- 양쪽 시트 모두에 만남이 적힘 → 어느 시트만 봐도 동선이 보임
- 동시 `bark` 두 개는 3D 연출에서 말풍선을 조금 늦춰 겹치지 않게 (로직 무관)


**EX1. 엑스트라 ✅**
- **루틴이 있는 NPC 이외의 인물은 등장하지 않는다** (관중·행인 등 배경 인물 없음)
- 화면에 보이는 모든 인물 = `character.csv`의 행 → 모두 로직으로 계산됨

### 4.11 행동 정의 — `action.csv` ✅
행동의 정의 자체를 데이터 테이블로 둔다. 파이썬은 이 표를 읽어 **모든 루틴 시트를 자동 검사**하고, Godot은 행동의 공통 규칙을 이 표에서 읽는다. 행동 추가·수정은 표만 고친다.
- 파일: `csv_edited/action.csv` — **행동 목록과 값은 CSV가 기준**. 이 절은 컬럼의 뜻만 적음

**정의 양식 (컬럼)**

| 구분 | 키 | 타입 | 설명 |
|---|---|---|---|
| 기본 | `id` | string | 행동 이름 (루틴의 `action` 값) |
| | `category` | enum: `move` `stay` `talk` `player` `state` `flow` `scene` `group` `combat` `item` | 분류 |
| | `name` | string | 한글 이름 |
| | `user` | enum: `npc` `event` `both` | 쓸 수 있는 시트 (4.10 ET4) |
| | `actor` | enum: `none` `optional` `required` | 이벤트 시트에서 수행자 지정 (4.10 ET4) |
| 입력 | `target` | enum: `none` `place` `character` `characters` `phil` `variable` `leader` `container` `lockable` | 대상 종류 (`characters` = 여러 명 `a\|b?`, `leader` = 주관자: 캐릭터 또는 이벤트, `container` = 보관함 — 비우면 바닥, `lockable` = 장소 또는 보관함) |
| | `param` | enum: `none` `place` `value` `bark_id` `situation_id` `scene_id` `item` | `param` 종류 (`situation_id` = 플레이어 상황, `event.csv`의 이벤트와 다름) |
| | `talk` | enum: `none` `optional` `required` | `talk_id`(참여 대화) 연결 |
| | `overhear` | enum: `none` `optional` `required` | `overhear_id`(엿듣기 대화) 연결 |
| | `journal` | bool | 노드 `journal`(일지) 허용 (4.13 JN6) |
| 시간 | `base_time` | enum: `travel` `time` `dialogue` `zero` `event` `scene` `leader` `forever` `item_act` `item_use` | 고유 시간 (이동 시간 / 시간 컬럼 / 대화 길이 / 0분 / `situation` 길이 / 컷신 / 주관자 / 무한 / `item_act_minutes` / 아이템의 `use_minutes`) |
| | `start` | bool | `start` 사용 가능 |
| | `duration` | enum: `forbid` `allow` | `duration` 사용 가능 |
| | `end` | enum: `forbid` `general` `deadline` `wait_limit` `auto_open` | `end`의 의미 (4.7 일반 규칙 / 마감 / 최대 대기 / 자동 해제 시각) |
| | `time_required` | bool | `duration`·`end` 중 하나 필수 |
| 판정 | `fail_pre` | list:fail | 행동 고유 사전 실패 코드 |
| | `fail_run` | list:fail | 행동 고유 진행 중 실패 코드 |
| 상호작용 | `interruptible` | bool | 트리거로 끊길 수 있는가 (기본값) |
| | `resume` | enum: `continue` `remain` `restart` `none` | 복귀 처리 (현재 위치에서 계속 / 남은 시간만 / 처음부터 / 없음) |
| | `player_talk` | enum: `absorb` `pause` `block` `none` | 진행 중 플레이어 말 걸기 — 대화 시간을 노드에 흡수 / 노드 정지 / 불가 / 해당 없음 (7.6) |
| 상태·연출 | `state` | list:state | 진행 중 상태값 (`moving`, `waiting`, `talking`, `following` …) |
| | `default_anim` | string | `anim` 칸이 비었을 때의 동작 |
| | `clears_fail` | bool | 성공 시 실패 정보 삭제 (4.9) |
| 메모 | `_purpose` | 메모 | 목적·성공 조건 |

**공통 규칙**
- **공통 실패는 `fail_pre`/`fail_run`에 적지 않는다** (행동 고유 실패만): 시간 FT1~FT4 (모든 행동) · 대화 FD1 (대화를 실행한 노드) · 엿듣기 FD2 `overheard` (`overhear_id`가 있는 노드) · 잠김 FA1 `locked` (`base_time` = `travel`인 이동 행동)
- 파이썬 검사 예: `target` 종류 불일치, 금지된 시간 컬럼 사용, `time_required`인데 시간 없음, `talk`/`overhear = required`인데 해당 칸이 비어 있음.
- **`actor` 공통 규칙**: 이벤트 시트에서 `actor`가 같은 장소에 없으면 행동 종류와 관계없이 `absent` (4.10 ET4-4) → `fail_pre`에 반복해서 적지 않음
- 처리 구간 복귀 `return` → 4.12 TR2 / 루틴 안 재사용은 런타임 `call` 대신 작성용 묶음 `tpl` → 4.16

### 4.12 트리거 시트 ✅
- 트리거(조건이 참이 되면 발동)는 루틴 시트와 **별도의 트리거 시트**에서 관리한다.

**TR1. 트리거 시트 파일 ✅**

| # | 규칙 |
|---|---|
| TR1-1 | **NPC·이벤트 모두** 가질 수 있음: `npc_005_trg`, `event_001_trg` (짝이 되는 루틴 시트와 같은 번호) |
| TR1-2 | **선택 사항** — 없으면 트리거 없음 (대부분의 이벤트는 없음) |
| TR1-3 | 트리거 시트는 있는데 짝이 되는 루틴 시트가 없으면 파이썬 오류 |
| TR1-4 | 이벤트 트리거의 `bark` 모드는 **화자(actor) 필수** (ET4와 같음, 컬럼 TR3) |

- 이벤트에 트리거가 필요한 경우 = **참여자와 무관한 일이 노드 도중에 생길 때**
  - 예: 아서 연설(`stay 20`) 중 필이 무대 난입(`phil_on_stage`) → 즉시 소동 분기 / 파티 중 폭설(`blizzard`) → 조기 종료
  - 참여자가 빠지거나(GC1) 수행자가 없는(ET4) 경우는 트리거 없이 자동 처리

**TR2. 처리 내용 위치 — 루틴 시트의 `on_` 구간 ✅**
- 트리거 시트 = **조건 목록** ("언제" + 어디로). 실제 행동 노드는 **루틴 시트의 `label` 구간**에 쓴다
- 노드 형식·실행기·검증이 하나, 처리 구간 재사용 가능, NPC의 모든 행동이 루틴 시트 한 장에 보임

```
npc_015_trg (낸시)
id        | cond             | mode | label
help_ned  | ned_knocked_out  | call | on_help_ned
fire      | hospital_fire    | jump | on_fire

npc_015 (낸시 루틴)
label        | action | target         | duration
work         | stay   |                | 240
             | end    |                |          ← 본 루틴 끝
on_help_ned  | seek   | ned            |          ← 처리 구간 (트리거 전용)
             | stay   |                | 15
             | return |                |          → 끊긴 노드로 복귀
on_fire      | move   | hospital_front |
             | goto   |                |          → work
```

| # | 규칙 |
|---|---|
| TR2-1 | 처리 구간 `label`은 **`on_`으로 시작** |
| TR2-2 | 처리 구간은 **본 루틴 뒤** (마지막 `end` 아래) |
| TR2-3 | 행 순서로 흘러서 `on_` 구간에 들어가면 파이썬 **오류** (트리거·`goto`·`branch`로만 진입) |
| TR2-4 | 트리거 시트의 `label`이 루틴 시트에 없으면 오류 |
| TR2-5 | `call`로 들어간 구간은 `return`으로 끝남 (없으면 경고) / `jump` 구간의 `return`은 오류 (TR4) |
| TR2-6 | `return` 행동을 `action.csv`에 추가 (flow, 0분) |

**TR3. 트리거 시트 컬럼 ✅**

| 키 | 타입 | 필수 | 기본값 | 설명 |
|---|---|---|---|---|
| `id` | string | ✅ | — | 시트 안에서 고유. 로그·세이브(보류 목록, `once` 소모)에 사용 |
| `cond` | 조건식 | ✅ | — | 발동 조건 (빈 칸 금지) |
| `mode` | enum: `jump` `call` `bark` | ✅ | — | 발동 방식 (TR4) |
| `label` | ref:label | `jump`·`call` | — | 처리 구간 (`on_`), `bark`이면 비움 |
| `param` | ref:bark | `bark` | — | 짧은 대사, `jump`·`call`이면 비움 |
| `actor` | ref:character | 이벤트 `bark` | — | 화자 — **이벤트 트리거 시트 전용** |
| `priority` | int | | `0` | 큰 숫자가 이김 (TR7) |
| `repeat` | enum: `once` `always` | | **`once`** | 안전한 쪽이 기본값, 반복은 명시 (TR6) |
| `cooldown` | int (분) | | `0` | 재발동 금지 시간 (TR6) |
| `force` | bool | | `FALSE` | 끊길 수 없는 노드도 끊음 (TR8) |
| `_note` | 메모 | | | |

```
npc_015_trg (낸시)
id,cond,mode,label,param,actor,priority,repeat,cooldown,force,_note
string,expr,enum:jump|call|bark,ref:label,ref:bark,ref:character,int,enum:once|always,int,bool,string
아이디,조건,방식,처리 구간,대사,화자(이벤트),우선순위,반복,재발동 대기(분),강제,메모
fire,hospital_fire,call,on_fire,,,80,once,,TRUE,병원 화재 → 대피
help_ned,ned_knocked_out,call,on_help_ned,,,50,once,,,네드 응급 처치
hi_phil,near(nancy, phil),bark,,bk015_hi,,5,always,30,,필 보면 인사
```

**파이썬 검증**

| 검사 | 결과 |
|---|---|
| `id` 중복 (시트 안) | 오류 |
| `cond` 빈 칸 / 식 오류 / 없는 변수·id | 오류 |
| `jump`·`call`인데 `label` 없음 / 루틴 시트에 없는 `label` / `on_`으로 시작하지 않음 | 오류 |
| `jump` 처리 구간에 `return` | 오류 |
| `bark`인데 `param` 없음 또는 `label` 있음 | 오류 |
| NPC 트리거 시트에 `actor` / 이벤트 `bark`에 `actor` 없음 | 오류 |
| `bark`에 `force` | 경고 |
| 같은 `priority`·같은 조건의 트리거 | 경고 |

**TR4. 발동 방식 `mode` ✅**

| `mode` | 진행 중 노드 | 처리 | 끝난 뒤 | 쓰임 |
|---|---|---|---|---|
| `jump` | 끊음 | `on_` 구간 | **돌아오지 않음** — 구간 안에서 `goto`로 본 루틴에 이어 붙임 | 루틴이 바뀌는 큰 사건 |
| `call` | 끊음 (복귀 지점 저장) | `on_` 구간 | `return` → **끊긴 노드로** (TR9) | 잠깐 반응 후 하던 일로 |
| `bark` | **끊지 않음** | `param`의 `bark_id`만 재생 | 그대로 진행 | 인사·혼잣말 (GT) |

- 예: 낸시 근무(`stay 240`) 중 `ned_knocked_out` → `jump`: 응급 처치 후 점심 일정으로 / `call`: 응급 처치 후 남은 시간 근무 / `bark`: "어머, 네드가?"만

| # | 규칙 |
|---|---|
| TR4-1 | `jump`·`call`로 끊긴 노드는 **실패가 아님** (4.8). `fail` 정보 변화 없음 |
| TR4-2 | `jump` 구간의 `return` = 파이썬 오류 |
| TR4-3 | `call` 구간에서 `goto`로 본 루틴에 나가면 복귀 지점 버림 → 그때부터 `jump`와 같음 |
| TR4-4 | 이동 중 끊기면 **길 위의 현재 위치**(진행도 %)에서 처리 시작, 처리 구간의 `move`는 거기서 출발 |
| TR4-5 | `bark` 모드는 끊김 막기(TR8)와 무관하게 발동 (플레이어 대화 중에는 평가 안 함, TR13) |
| TR4-6 | 이벤트의 `bark` 모드는 화자(`actor`) 필요, 이벤트 장소에 없으면 건너뜀 |
| TR4-7 | 공동 구간과의 관계는 TR12 |

- `set` 모드(끊지 않고 변수만 변경)는 두지 않음 → 다른 시트가 원래 조건을 직접 읽음 (변수 출처를 늘리지 않음)

**TR5. 발동 시점 — 참이 되는 순간 ✅**
- 직전 분 거짓 → 이번 분 참일 때만 발동 (참인 동안 계속 발동하면 `call` 복귀 직후 재발동 → 무한 반복)

| # | 상황 | 처리 |
|---|---|---|
| TR5-1 | 루프 시작에 이미 참 (예: `loop >= 4`) | 시작 직전은 거짓으로 간주 → 첫 평가 때 발동 |
| TR5-2 | 끊길 수 없는 노드 중 (TR8) | **보류** → 노드 종료 시 아직 참이면 발동, 거짓이 됐으면 취소 |
| TR5-3 | 같은 분 우선순위에서 밀림 (TR7) | TR5-2와 같이 보류 → 이긴 트리거 처리 후 재판정 |
| TR5-4 | 플레이어 대화 중 (시간 정지) | 평가 안 함. 대화 효과는 노드 종료 시 적용(7.3) → 다음 분에 판정 |

**TR6. 반복 `repeat` / `cooldown` ✅**

| 컬럼·값 | 의미 | 예 |
|---|---|---|
| `repeat` = `once` | 루프당 한 번 (루프가 바뀌면 다시 켜짐) | `ned_knocked_out` → 도우러 감 |
| `repeat` = `always` | 다시 거짓 → 참이 될 때마다 | `near(nancy, phil)` → 볼 때마다 인사 |
| `cooldown` | 발동 후 N분 동안 재발동 안 함 (비우면 0). 그사이 참이 되면 **보류하지 않고 버림** | `hi_phil`: `always`, `cooldown 30` |

- "여러 루프에 걸쳐 한 번"은 조건식에 기억 사용 (`!mem.nancy_met_phil`) — `repeat` 값을 늘리지 않음
- `cooldown`은 경계를 들락날락할 때의 깜빡임(인사 폭주) 방지용

**TR7. 우선순위 `priority` ✅**

| # | 규칙 |
|---|---|
| TR7-1 | 정수, **큰 숫자가 이김**. 비우면 `0` |
| TR7-2 | 같은 분에 `jump`·`call`이 여럿 → **가장 높은 하나만** 실행 |
| TR7-3 | 같은 우선순위 → **트리거 시트의 행 순서** (위쪽 먼저) |
| TR7-4 | 밀린 트리거는 **보류** → 매분 재판정, 조건이 거짓이 되면 취소 |
| TR7-5 | 보류된 트리거는 **처리 구간이 끝난 뒤** 발동. 지금 처리 중인 것보다 높으면 바로 발동 (TR10) |
| TR7-6 | `bark` 트리거는 `jump`·`call`과 **따로 경쟁**. 같은 분에 여럿이면 가장 높은 하나만, 나머지는 **버림** |

- "처리 구간이 끝남" = `call`은 `return` 시 / `jump`(또는 `call`에서 `goto`로 나감)는 **본 루틴 `label`에 도착한 순간**
- 우선순위는 **한 NPC 안에서만** 비교
- 예: 낸시 10:20 `fire`(80)·`help_ned`(50) 동시 → 대피 먼저, `help_ned` 보류 → 10:35 본 루틴 복귀 시 네드가 아직 기절 중이면 발동, 깨어났으면 취소

**작성 가이드 (권장)**

| 범위 | 용도 |
|---|---|
| 0~9 | `bark` |
| 10~49 | `call` 작은 반응 |
| 50~89 | `jump`·`call` 큰 사건 |
| 90~100 | `force` 응급 (TR8) |

**TR8. 끊김 막기 — `interruptible` / `force` ✅**

| # | 규칙 |
|---|---|
| TR8-1 | 루틴 노드에 **`interruptible` 컬럼**. 비우면 `action.csv` 기본값, `TRUE`/`FALSE`로 그 노드만 변경 |
| TR8-2 | 끊길 수 없는 노드 → `jump`·`call` **보류**, 노드 종료 시 재판정 (TR5-2) |
| TR8-3 | 트리거 시트 **`force`** = `TRUE` → 끊길 수 없는 노드도 끊음 (응급) |
| TR8-4 | `force`로도 못 끊음: **`scene`**(끝나면 판정) / **플레이어 대화 중**(평가 안 함, TR13) |
| TR8-5 | `bark` 모드는 무관 (TR4-5) |
| TR8-6 | `start` 전 대기는 앞 노드의 연장(4.7) → 끊김 여부도 앞 노드를 따름 |

```
브루스 시트
cash  | stay | | 30 | interruptible: FALSE     ← 현금 수송 중 끊김 금지

npc_011_trg
drunk | bar_open      | jump | on_bar  |              ← 수송 중이면 보류
fire  | hospital_fire | jump | on_fire | force: TRUE  ← 수송 중이어도 끊음
```

**공동 구간에서의 끊김 (GC3)**

| 참여자 `join` | 주관자 현재 노드 | 참여자 트리거 |
|---|---|---|
| 끊김 가능 | 끊김 가능 | 발동 → 빠짐 (GC1) |
| 끊김 가능 | **끊김 금지** | **보류** — 주관자 노드가 "아무도 못 빠짐"을 정함 |
| **끊김 금지** | 무관 | 보류 (이 참여자만 끝까지) |

- `force` 트리거는 표와 무관하게 빠짐

**`action.csv` 기본값 변경**
- `talk` → `interruptible = TRUE` (7.3 DC2: 트리거가 `talk`을 끊어 상황 변화 처리). 끊긴 대화의 **효과는 적용 안 함**, 이미 들은 대사의 기억은 유지 (7.4)
- `join` → `interruptible = TRUE` (GC3). 막을 때는 주관자 노드나 `join` 노드에 `FALSE`

**TR9. 복귀 규칙 (`call` → `return`) ✅**

| `resume` | 의미 | 행동 |
|---|---|---|
| `continue` | 현재 상태에서 이어감 (목적지 그대로, 남은 길 재계산) | `move` `seek` `escort` |
| `remain` | **남은 시간만큼** (`duration` − 진행 시간) | `stay` `follow` `end` |
| `restart` | 처음부터 다시 (사전 검사 포함) | `wait_until` `command` `join` |
| `none` | 이어 하지 않음 → 다음 행 | `talk` `interrupt` |

| # | 규칙 |
|---|---|
| TR9-1 | `return` → 끊긴 노드로 가서 `resume` 값대로 |
| TR9-2 | 시간 재검사: 마감(`deadline`) 또는 `duration`+`end` 노드는 남은 일이 `end`를 넘으면 **`overtime`** / `duration` 없는 일반 `end`가 지났으면 **그냥 끝남** (실패 아님) |
| TR9-3 | `start` 전 대기 중 끊겼는데 복귀 시 `start`가 지남 → **`late`** |
| TR9-4 | `none` → 다음 행(또는 `next`)으로, 성공이 아니므로 대화 효과 미적용·실패 정보 유지 |
| TR9-5 | 처리 중 `!HH:MM`이 지난 경우 → TR11 |
| TR9-6 | **자동 복귀 이동**: 끊긴 노드가 실행되던 장소와 지금 장소가 다르면 먼저 그곳으로 걸어감. 이동 시간은 노드 시간에 포함 (`remain` 감소, `end` 검사 반영). 잠겨 있으면 `locked` 실패. `continue`(이동 행동)는 경로 재계산이라 불필요 |

- 예: 낸시 병원 근무 중 `call on_help_ned` → 광장에서 처치 → `return` → 병원으로 자동 이동 → 남은 근무
- 자동 이동은 **복귀 전용** (공동 행동의 "자동 이동 없음" GB1과 별개)
- `action.csv` 조정: `join` → `restart` (다시 합류 시도, GB4·GB5) / `end` → `remain` (`none`이면 `on_` 구간으로 흘러드는 오류)

**TR10. 중첩 — 깊이 1 ✅**

| # | 규칙 |
|---|---|
| TR10-1 | 처리 구간 중에는 **지금 처리 중인 트리거보다 높은** `jump`·`call`만 발동. 같거나 낮으면 보류 |
| TR10-2 | **중첩 없음 (깊이 1)** — 복귀 지점은 항상 하나 |
| TR10-3 | 높은 `call`이 끼어듦 → 기존 처리 구간 버림, 새 구간 실행. 복귀 지점은 **원래 본 루틴의 끊긴 노드** 유지 |
| TR10-4 | 높은 `jump`가 끼어듦 → 처리 구간·복귀 지점 모두 버림 |
| TR10-5 | **버려진 처리 구간의 트리거는 "발동 안 한 것"으로 되돌려 보류** (`once` 소모 안 함) → 조건이 아직 참이면 새 처리 후 다시 발동 |
| TR10-6 | `jump` 구간 중(복귀 지점 없음) 높은 `call` → 복귀 지점 = 지금 실행 중인 jump 구간 노드 |
| TR10-7 | 처리 구간 노드도 `interruptible`(TR8)을 따름 |

- 예: 낸시 `help_ned`(50) 처리 중 `fire`(80) → 화재 처리 → `return` 직후 보류된 `help_ned` 재발동 → 네드 돕기 → 병원 복귀 (TR10-5가 없으면 네드를 잊음)
- 깊이 2 이상은 시간 재검사·자동 복귀 이동이 겹쳐 예측이 어려움 → TR10-5의 "처음부터 다시"로 대신함

**처리 구간 판별**
- 루틴 시트는 **본 루틴 영역 / 처리 구간 영역**(첫 `on_` label부터 끝까지)으로 나뉜다 → **현재 행이 첫 `on_` label 아래면 처리 구간 중**
- 실행이 본 루틴 영역의 행으로 넘어가는 순간 처리 구간 종료 (`jump`·`call` 공통)

| 실행 정보 (NPC별) | 설정 | 해제 |
|---|---|---|
| `handler_priority` | 트리거가 `on_` 구간으로 보낼 때 = 그 트리거의 우선순위 | 본 루틴 영역으로 나갈 때 |
| `return_point` | `call` 발동 시 = 끊긴 노드 | `return`, 또는 본 루틴으로 나갈 때 |

| 경계 상황 | 처리 |
|---|---|
| `goto on_other` (다른 `on_` 구간) | 처리 구간 유지, `handler_priority` 그대로 |
| 트리거 없이 `branch`·`goto`로 `on_` 진입 | `handler_priority = 0` (모든 트리거 평소대로) |
| 처리 구간 안에서 `end` | 처리 구간 상태 유지 → 파이썬 **경고** |

- 파이썬 검증 추가: **첫 `on_` label 아래에 `on_`이 아닌 label이 있으면 오류**
- **처리 구간에서 이어지는 행을 어디에 둘지** (2026-12-18 — 위 오류 8곳이 이 기준이 없어 생김)
  - 처리 뒤 **평소 생활로 돌아가는 줄기**(파티·귀가 등)는 **본 루틴 영역**(첫 `on_` 위)에 두고, `on_` 구간에서 `next`·`goto`로 보냄 → 그 행에 닿는 순간 처리 구간이 끝나 트리거가 평소대로 (예: 아서 `on_saved` → `to_party`, 마사·루시의 `to_party`와 같은 자리)
  - **처리 구간에 남아야 하는 것**(여러 `call` 구간이 함께 쓰는 몸통 — `return`이 복귀 지점을 써야 함 · 죽음처럼 다른 트리거가 걸리면 안 되는 상태)은 `on_` 이름 (예: 프랭크 `on_ar_go` · 바니 `on_dead`)
  - `on_` 구간의 마지막 행이 다음 `on_` 구간으로 이어져야 하면 `next`에 그 label을 적음 (`goto on_other`와 같음 — 행 순서에 맡기지 않음, TR2-3)
- 세이브에 `handler_priority`, `return_point`, 보류 목록 함께 저장

**TR11. 처리 구간 vs 고정 일정(`!HH:MM`) ✅**
- 일반 트리거 → **강제 시작이 이김** / `force` 트리거 → **처리 구간이 이김**, 끝난 직후 일정 시작

| # | 규칙 |
|---|---|
| TR11-1 | 감시하는 `!` 노드 = 본 루틴에서 **기준 행보다 아래**. 기준 행 = 지금 본 루틴 행 (처리 구간 중이면 트리거가 끊은 행) |
| TR11-2 | 시각이 지난 `!` 노드가 여럿 → **가장 아래 행**으로, 사이 행은 건너뜀 |
| TR11-3 | 일반 처리 구간 중 `!` 시각 → 처리 구간·복귀 지점 **버리고** `!` 노드 시작. 버려진 트리거는 **소모** (보류로 되돌리지 않음 — 되돌리면 일정 노드를 바로 끊음) |
| TR11-4 | `force` 처리 구간 중 `!` 시각 → `!` 노드 **대기**, 처리 구간이 끝나는 순간(`return`·본 루틴 도착) 바로 시작. 늦어도 **`late` 아님** |
| TR11-5 | `scene` 중 → 컷신 종료 후 시작 (실패 아님) |
| TR11-6 | 플레이어 대화 중에는 시간이 멈추므로 충돌 없음 |

- 예: 아서 `!09:00 join ceremony`, 08:50 화재 트리거 → 일반 `call`: 09:00 행사로, 화재 트리거 소모 / `force call`: 09:15 `return` 직후 행사 합류 (GB4·GB5, 행사가 떠났으면 `timeout`)

**TR12. 트리거와 공동 구간 ✅**

**참여자에게 걸릴 때**

| 단계 | 처리 | 근거 |
|---|---|---|
| 발동 가능 | `join` 노드 + 주관자 현재 노드 모두 끊김 가능 | TR8 |
| 발동 | 공동 구간에서 빠짐 (필수 → 주관자 `absent` / 선택 → 계속) | GC1 |
| `call` 복귀 | `join` = `restart` → 자동 복귀 이동 → 재합류 시도. 구간이 열려 있고 주관자가 그곳에 있으면 합류, 아니면 `join`의 `end`에서 `timeout` | TR9-6, GB4·GB5 |
| `bark` | 빠지지 않음 | TR4 |

**주관자에게 걸릴 때 — `jump` = 취소, `call` = 일시 정지**

| # | 규칙 |
|---|---|
| TR12-1 | 주관자 `call` → 공동 구간 **일시 정지**, 참여자는 `join` 노드에서 대기 (`waiting`) |
| TR12-2 | 주관자 `return` → 자동 복귀 이동(TR9-6) 후 끊긴 노드부터 이어감, 참여자 다시 따라감 |
| TR12-3 | 정지 중에도 참여자의 트리거·`!` 강제 시작은 동작 → 자기 일정대로 빠짐 (GC1). 정지가 무한정 길어지지 않는 자연스러운 한계 |
| TR12-4 | 정지 중 참여자에게 말 걸기 → 참여자 `join` 노드의 `talk_id`/`overhear_id` (GD2) |
| TR12-5 | 주관자의 `call` 구간이 본 루틴으로 나가거나(TR4-3), 높은 `jump`로 바뀌거나(TR10-4), 강제 시작에 버려지면(TR11-3) → 그 순간 **취소** (GC2) |
| TR12-6 | 이벤트 주관자도 같음 (예: 경매 중 소동 `call` → 진정 후 재개) |

- 예: 마리아 가족 식사 중 07:40 초인종 `call`(3분) → 브루스·토미 대기 → 07:43 복귀 후 남은 식사 / 토미의 `!07:45 move school` → 토미만 빠짐

**TR13. 평가 시점·같은 분 처리 순서 — "분 시작 상태" 기준 ✅**
- 같은 분에 **다른 NPC가 바꾼 것은 다음 분부터** 보인다 → 처리 순서와 무관하게 결과가 같다 (결정성)

| 단계 | 매 로직 1분 |
|---|---|
| 0 | 분 시작 상태 **기록** (변수, 위치, 문 상태, 노드, 공동 구간) |
| 1 | 예약된 세계 변화 적용 (`seal` 자동 해제 DL1 등) |
| 2 | **트리거 평가** — 모든 NPC·이벤트 조건을 기록된 상태로 계산, 직전 분과 비교 (TR5) |
| 3 | 트리거 결과 적용 (끊기·처리 구간 이동·보류, TR7·TR8·TR10·TR11) |
| 4 | **노드 실행** — 0분 노드를 이어 처리, 시간이 드는 노드에서 멈춤. 사전 검사는 **기록된 상태**로 |
| 5 | 진행 (이동 진행도, 남은 시간) → 다음 분 |

| # | 규칙 |
|---|---|
| TR13-1 | **자기 자신이 바꾼 것은 즉시** 보임 (루시 `unlock` → 바로 `branch restaurant.state == open` 참) |
| TR13-2 | **다른 NPC가 바꾼 것은 다음 분** (23:00 루시 `unlock` / 네드 `move restaurant` → 네드 `locked`, 23:01이면 성공) |
| TR13-3 | 같은 분에 같은 변수에 다른 값 → 고정 순서(**이벤트 → NPC, `sheet_num` 오름차순**)로 처리해 나중 것이 남음 + 실행 로그 경고 |
| TR13-4 | 공동 구간도 같음 — 07:30 `join` 도착 → `gather`는 07:31에 봄 (GB2) |
| TR13-5 | 플레이어 대화 중(시간 정지) → 0~5단계 전체 멈춤. 대화 효과는 노드 종료 시 적용, 다음 분 기록에 반영 |
| TR13-6 | 플레이어 개입 이벤트는 **발생한 분의 다음 분** 기록에 들어감 |

> 작성 요령: **"다른 사람이 바꾼 것을 보려면 1분 걸린다."** 23:00에 문을 여는 NPC가 있으면 들어갈 NPC는 23:01 이후로 쓴다.

### 4.13 필의 일지 — `journal` 노드 컬럼 ✅
- 필이 **루프마다 겪은 일**을 시간 순으로 모아 플레이어에게 보여 준다. **시스템(분기·판정)에는 영향 없음**
- `mem.키`(4.5, 조건식에서 읽는 시스템 기억)와 별개 → `journal`은 조건식에서 읽을 수 없음

| # | 규칙 |
|---|---|
| JN1 | **기록 조건**: 노드 진행 중 **한 번이라도** 필과 **같은 공간**(RM9, 이동 중이면 같은 길)에 있었고 + 노드 **성공**. 필이 직접 참여한 노드(`talk_id` 대화, `interrupt`·`escort`·`command`)는 항상 해당. 플레이어 대화 중(시간 정지)도 같은 장소로 봄 |
| JN2 | **시각·순서**: 일지에는 **노드 시작 시각**을 적고 그 순서로 정렬. 기록은 성공 판정 순간 |
| JN3 | **작성**: 셀에 **문장을 직접** 씀, **필의 시점** ("네드에게 붙잡혀 보험 이야기를 들었다"). 다국어는 나중에 파이썬이 문자열 테이블로 추출 (8장 다국어와 함께) |
| JN4 | **공동 구간**: **주관자 노드의 `journal`만** 기록 (GC4와 같은 원칙). 참여자 `join`의 `journal`은 `gather` 대기 중에만. 이벤트도 이벤트 노드에 씀 |
| JN5 | **중복**: 같은 노드는 한 루프에 **처음 한 번만** 기록 (`goto` 반복, `always` 트리거 처리 구간 등) |
| JN6 | **쓸 수 있는 행동**: 흐름 노드(`branch` `goto` `return`)는 금지 (파이썬 오류). 나머지는 0분 행동 포함 가능 (예: `lock` → "루시가 식당 문을 잠그는 걸 봤다") |
| JN7 | **저장·보기**: 루프별 목록 `loop, time, place, who(노드 주인 id), text`. **루프가 바뀌어도 지우지 않음**, 세이브에 저장. 화면은 루프별 탭 → 시간 순 목록 (UI는 나중에) |

```
label | start | duration | action | target   | journal
      | 06:30 |          | move   | hospital |
work  |       | 240      | stay   |          | 병원에서 바쁘게 일하는 낸시를 봤다
```

**나중에 연결할 것**

| # | 규칙 |
|---|---|
| JN8 | **일지의 두 출처**: 필 혼자 한 일은 `player_action.csv`의 `journal`, 대화 안의 선택 결과는 대사 시트의 `journal` (아래 둘 다 연결 끝) |

- ✅ 필 혼자 한 일(네드를 때림 등) → `player_action.csv`의 `journal` (5.1 PA8)
- ✅ 대화 안의 선택 결과 → 대사 시트의 `journal` 컬럼 (아래 JN9~JN15)

**대사 시트의 일지 (JN9~JN15)** ✅
| # | 규칙 |
|---|---|
| JN9 | 대사 시트에 `journal` 컬럼. 어느 줄에나 (주로 선택지 줄·대답 줄) |
| JN10 | 필이 고른 **경로가 그 줄을 지나가면** 기록 (`*poem` → "리타에게 시를 읊어 줬다") |
| JN11 | 기록 시각 = **대화 시작 시각** (JN2). 한 대화에서 여러 줄이면 행 순서 |
| JN12 | 엿들은 대화(`npc`·`mono`)도 가능 — 필이 그 줄을 **들은 순간** 기록 (`mem`과 같은 시점, 7.4) |
| JN13 | 같은 줄은 한 루프에 한 번 (JN5) — `->` 반복해도 한 번 |
| JN14 | 노드 `journal`과 대사 `journal`이 둘 다 있으면 **둘 다** 기록 (노드 = 큰 줄기 "낸시와 이야기했다", 대사 = 세부 "낸시의 출신 학교를 알아냈다") |
| JN15 | **책갈피로 시작한 루프**: 탭 첫 줄에 고정 문구 "기억을 따라 {time}까지 같은 하루를 보냈다" → 그 뒤는 불러온 순간부터 기록. 재현 구간은 기록하지 않음 (6.4 BM7) |

### 4.14 장소 안의 위치 — `spot` ✅

| # | 규칙 |
|---|---|
| SP1 | **원칙**: 로직에 영향을 주면 **장소**, 보이기만 하면 **spot** (예: 식당 카운터·테이블 = spot / 유치장 = 장소). 장소 안 위치가 판정에 영향을 주기 시작하면 장소로 쪼갬 |
| SP2 | **정의**: spot **목록의 원본 = `csv_edited/spot.csv`** (이름·하위 slot 수·기본 동작, SP16). **위치·방향**은 지금은 배치 편집기 `map/layout.json`, 나중에는 Godot 장소 장면의 `Marker3D`. Godot 도구가 Marker3D 목록을 내보내면 파이썬이 `spot.csv`와 대조 (SP15). 모든 장소에 **`entry`**(캐릭터)와 **`i_entry`**(아이템) spot 필수 (SP8) — 이 둘은 `spot.csv`에 적지 않음 |
| SP3 | **노드 컬럼 `spot`** 추가 |
| SP4 | **빈 값**: `move` → 그 장소의 `entry` / 머무는 행동 → **지금 자리 그대로** / `anim` → spot 기본 동작 → `action.csv`의 `default_anim` 순 |
| SP5 | **장소 안 이동 시간은 노드 시간에 흡수** (로직 시간 없음). 플레이어가 나중에 오면 NPC는 이미 그 spot에 배치 |
| SP6 | **여러 명**: 하위 slot에 고정 순서(먼저 온 순, 같으면 `sheet_num` 순)로 배정, 없거나 모자라면 주변 자동 배치. 공동 구간은 **주관자 노드의 spot** 공유. 대화 중 서로 마주 봄 |
| SP7 | **이벤트**: 노드 spot = `actor`의 위치, `actor`가 없으면 참여자 집합 위치 |
| SP8 | **아이템 spot 분리** ✅ — 아래 SP8-1~SP8-7 |
| SP9 | **침대 spot** ✅ — 캐릭터 spot(`Spots`) 중 **`bed_` 접두어** = 잘 수 있는 곳. 한 spot에 한 명 (2인용 침대 = `bed_1`·`bed_2` 두 개, 소파 = `bed_sofa`), 하위 slot 없음. 규칙은 6.1 BD1~BD6 |

**SP8 아이템 spot** ✅
| # | 규칙 |
|---|---|
| SP8-1 | Godot 장소 장면에서 노드를 **`Spots`(캐릭터) / `ItemSpots`(아이템)**로 나눔. 아이템 spot 이름은 **`i_` 접두어** |
| SP8-2 | 모든 장소에 `entry`와 **`i_entry`** 둘 다 필수. `i_entry`는 바닥 구석·테이블 위처럼 아이템이 놓여도 자연스러운 곳 |
| SP8-3 | 여러 개가 놓이는 아이템 spot은 **하위 slot** → 순서대로 놓고 모자라면 주변 자동 배치 (SP6 방식) |
| SP8-4 | **필이 떨어뜨린 아이템** = 3D에서 실제 떨어진 위치. 로직은 장소만, 위치는 연출 데이터로 따로 저장 (세이브 포함) → 다시 와도 같은 자리 |
| SP8-5 | **NPC가 놓은·떨어뜨린 아이템, 처음 배치 아이템** = 지정한 아이템 spot, 비우면 `i_entry` |
| SP8-6 | NPC가 아이템을 주우러 갈 때 = 아이템 근처로 걸어감 (장소 안 이동, 로직 시간 없음 SP5) |
| SP8-7 | 파이썬 검사: 캐릭터 행동에 `i_` spot, 아이템 행동에 캐릭터 spot → 오류 |

```
restaurant (Godot 장면)
├─ Spots
│  ├─ entry        ← 캐릭터 기본 도착 지점 (필수)
│  ├─ counter      ← 기본 동작 wipe
│  └─ table_1      ← slot_a / slot_b / slot_c (기본 동작 sit)
└─ ItemSpots
   ├─ i_entry      ← 아이템 기본 위치 (필수) / slot_a, slot_b, slot_c
   └─ i_counter    ← 카운터 위

루시 시트
action | target     | duration | spot    | anim
move   | restaurant |          | counter |         ← 식당 도착 후 카운터로
stay   |            | 60       |         |         ← 그대로 카운터, spot 기본 동작 wipe
stay   |            | 30       | kitchen | cook    ← 주방으로 옮겨 요리
```

- 동작 결정 순서: **노드 `anim` → spot 기본 동작 → `default_anim`**
- `stay`는 노드 `anim`과 spot 기본 동작이 **둘 다 없으면 파이썬 경고** → `action.csv` `default_anim`(`stay` = `idle`)으로 재생. 경고 목록은 그래픽 단계에서 동작을 채울 때 씀 (2026-12-18 — 93곳, 오류에서 경고로)

**spot 이름 규칙 (SP10~SP15)** ✅ — SP2·SP8·SP9를 한곳에

| # | 규칙 |
|---|---|
| SP10 | 영어 snake_case, **장소 이름을 붙이지 않음** (`counter`, `restaurant_counter` 아님). 전체 이름 `restaurant/counter`는 보고서·오류 메시지에만 |
| SP11 | 장소 안에서만 고유 (다른 장소의 `counter`와 겹쳐도 됨) |
| SP12 | 예약 이름·접두어 — 아래 표 |
| SP13 | **하위 slot**: 자식 노드 이름 `1`, `2`, `3` … (SP6·SP8-3) |
| SP14 | 예약 접두어가 아닌 이름(`counter`, `window`)은 자유. 기본 동작은 `spot.csv`의 `anim` (SP16) |
| SP15 | 파이썬 검사: 루틴·`container.csv`·`item_init.csv`·`character.csv`(`bed`)의 spot이 `spot.csv`에 없음(`entry`·`i_entry`·`door_…` 제외 — `door_…`는 SP17-5) → 오류 / `spot.csv`에 같은 장소·같은 이름 둘 · 없는 장소 → 오류 / `spot.csv`에 있는데 아무도 참조하지 않음 → 참고 / (Godot 단계) Marker3D 목록과 `spot.csv`가 다름(남거나 빠짐) · `Spots`에 `i_`, `ItemSpots`에 `i_` 아닌 이름 → 오류 |
| SP16 | **`spot.csv`** 열 = `place, name, slots, anim, _note` (`entry`·`i_entry`·`door_…`는 행 없음). 좌표는 넣지 않음 (SP2). 종류는 이름 접두어로 (`i_` 아이템 · `bed_` 침대 · `seat_` 의자 · 그 밖 캐릭터). `place.csv`와 같은 묶음 순서·`#──` 구분 줄. 1인 침대도 `bed_1` (늘려도 이름 그대로). 예비 침대(필이 다른 곳에서 잘 때) = 거실 소파 `bed_sofa` · 병실 `bed_1`·`bed_2` · 유치장 `bed_cell` |
| SP17 | **문 앞 spot `door_{이름}`** (예약 접두어) = 지금 장소에 있는 문의 앞, 지금 장소 쪽. 이름 = **문 너머 장소 id** (기본), 문에 `name`이 있으면 그 이름. **문 목록**(지금은 `map/layout.json` `doors`, 나중엔 Godot 문 노드)에서 **자동으로 생김** → `spot.csv`에 행을 두지 않음 (`entry`와 같음). 야외끼리 길로 이어진 연결(`place_link`)은 문이 아니라 `door_` spot이 없음 |
| SP17-1 | **안팎** = spot이 속한 장소로 정함. 예: 숙소4 **바깥** 문 앞 = `lodg_hall`의 `door_lodg_rm4` · **안쪽** 문 앞 = `lodg_rm4`의 `door_lodg_hall` |
| SP17-2 | **문이 여럿**: 너머가 다르면 이름이 저절로 갈림. 같은 장소에서 너머가 같은 문이 둘 이상이거나, 울타리 입구처럼 너머가 길이면 → 문에 `name` 필수 (예: 공원 입구 `north`·`east` → `park`의 `door_north`·`door_east`) |
| SP17-3 | 열린 통로(RM8 `opening`)도 문과 같이 `door_` spot이 생김 |
| SP17-4 | 묶음(`tpl`)에서 예약 이름 대입 가능 — 예: `door_{self.home}` (TP3) |
| SP17-5 | 파이썬 검사: 그 장소에 없는 문 이름 → 오류 / 너머가 같은 문이 둘인데 장소 id로 부름(어느 문인지 모름) → 오류 / 문 이름이 그 장소의 다른 spot 이름과 겹침 → 오류 |

| 이름 | 노드 | 의미 | 근거 |
|---|---|---|---|
| `entry` | `Spots` | 캐릭터 도착 위치 (필수) | SP2 |
| `i_entry` | `ItemSpots` | 아이템 기본 위치 (필수) | SP8-2 |
| `i_…` | `ItemSpots` | 아이템·보관함 spot | SP8-1 |
| `bed_…` | `Spots` | 잘 수 있는 곳, 한 명 | SP9 |
| `seat_…` | `Spots` | 앉을 수 있는 곳 → 필의 [기다리기] (TS4), NPC 앉는 동작 기본값 | TS4 |
| `door_…` | `Spots` | 문 앞 — 문 목록에서 **자동으로 생김**, `spot.csv`에 없음 | SP17 |

### 4.15 루틴 시트 노드 컬럼 ✅
- 시트 이름: `npc_{nnn}` / `event_{nnn}` (4.10 ET1). 행 번호는 파이썬이 자동 부여 (4.6)
- 판정에 쓰는 컬럼(1~15)은 왼쪽, 보이기만 하는 컬럼(16~18)은 오른쪽 → 구글 시트에서 16번부터 접으면 로직만 보임

| # | 키 | 타입 | 그룹 | 설명 |
|---|---|---|---|---|
| 1 | `label` | string | 구분 | 점프 대상·구간 시작, 처리 구간은 `on_` (4.6, 4.12 TR2) |
| 2 | `cond` | 조건식 | 언제 | 실행 조건 (4.5) |
| 3 | `start` | 시각 | 언제 | `HH:MM` / `!HH:MM` 강제 시작 (4.7) |
| 4 | `duration` | int (분) | 언제 | 지속 시간 |
| 5 | `end` | 시각 | 언제 | 행동별 의미 (`action.csv`의 `end`) |
| 6 | `action` | ref:action | 무엇을 | 행동 (4.11) |
| 7 | `actor` | ref:character | 누가 | **이벤트 전용** (4.10 ET4) |
| 8 | `target` | 행동별 | 누구에게·어디로 | 장소·캐릭터·`a\|b?`·변수 |
| 9 | `param` | 행동별 | 추가 값 | 장소·값·bark_id·situation_id·scene_id·아이템 |
| 10 | `talk_id` | ref:dialogue | 대화 | 플레이어 참여 (7.1) |
| 11 | `overhear_id` | ref:dialogue | 대화 | 엿듣기 (7.1) |
| 12 | `next` | ref:label | 결과 | 성공 (4.8) |
| 13 | `else` | ref:label | 결과 | `cond` 거짓 |
| 14 | `fail` | ref:label | 결과 | 실패 |
| 15 | `interruptible` | bool | 규칙 | 비우면 `action.csv` 기본값 (4.12 TR8) |
| 16 | `spot` | string | 연출 | 장소 안 위치 (4.14) |
| 17 | `anim` | string | 연출 | 동작 (4.14 SP4) |
| 18 | `journal` | string | 일지 | 필의 일지 문장 (4.13) |
| 19 | `_note` | 메모 | 메모 | |

| # | 규칙 |
|---|---|
| NC1 | **모든 노드에 `cond`**. 비우면 참, 거짓이면 건너뜀 (`else`, 비면 다음 행). 예외: `wait_until`의 `cond` = 기다리는 조건 |
| NC2 | `set`의 `param`은 **식 허용** (예: `fire_stage + 1`), 파이썬 검사 |
| NC3 | `cond` 거짓으로 건너뛴 노드는 실패 정보·일지에 영향 없음 |
| NC4 | `talk_id`·`overhear_id`·`journal` 사용 가능 여부는 `action.csv` 값으로 파이썬 검사 |

```
label | cond      | start  | duration | action | target     | param      | talk_id         | fail    | spot    | anim  | journal
      |           | 06:30  |          | move   | hospital   |            |                 | late_in |         |       |
work  |           |        | 240      | stay   |            |            | tk015_work |         | desk    | write | 병원에서 바쁘게 일하는 낸시를 봤다
      | loop >= 3 |        |          | bark   |            | bk015_sigh |                 |         |         |       |
      |           | !12:00 |          | move   | restaurant |            |                 |         |         |       |
```

### 4.16 묶음 — `tpl` 시트 / `tpl` 행 ✅
- 같은 행동 묶음을 여러 곳에서 쓸 때 **런타임 `call`은 두지 않는다** (복귀 지점이 두 종류가 되어 4.12 TR10 "깊이 1"이 깨짐)
- 대신 **작성용 묶음**: 구글 시트 **`tpl` 한 장**에 모든 묶음을 넣고, 루틴에서는 `tpl` 한 줄 → **파이썬이 변환할 때 그 자리에 행을 펼침** → 실행기는 펼친 행만 봄 (결정성·TR10 그대로)
- 파일: `csv_edited/tpl.csv` (`breakfast`, `go_home`, `stage_force` — 레일 단계 노드 6.6 RL12-3)

```
tpl
tpl       | params | label | action | target      | duration | anim  | _note
breakfast | work   |       | move   | lodg_dining |          |       | 아침 먹고 출근
          |        |       | stay   |             | 30       | eat   |
          |        |       | move   | {work}      |          |       |
#────────── go_home
go_home   |        |       | move   | {self.home} |          |       | 집에 가서 잠
          |        | sleep | sleep  |             |          |       | spot = {self.bed}, 시간 비움 = day_end까지 (6.1)
          |        |       | end    |             |          |       |

루시 시트
label | cond      | action | target    | param
      |           | tpl    | breakfast | work=restaurant
      | loop >= 3 | tpl    | go_home   |
```

| # | 규칙 |
|---|---|
| TP1 | `tpl` 시트 컬럼 = **`tpl`, `params` + 노드 컬럼 19개** (4.15). `tpl` 칸에 이름이 있는 행 = 묶음 시작, 다음 이름까지 같은 묶음 |
| TP2 | `params`(첫 행만) = 받는 값 이름 (여러 개는 `\|`). 본문에서 `{work}`로 사용 |
| TP3 | **예약 이름 `{self.…}`** = 쓰는 NPC의 `character.csv` 값 자동 대입 (예: `{self.home}`, `{self.bed}`, `{self.id}`) |
| TP4 | `tpl` 행: `target` = 묶음 이름, `param` = `key=value` (여러 개는 `\|`). `tpl` 행의 `cond`·`start`·`label`은 **펼친 첫 행**에 붙음 |
| TP5 | 묶음 안 `label`은 펼칠 때 자동 고유화 (예: `go_home#1.bedtime`) → 여러 번 써도 충돌 없음 |
| TP6 | 묶음 안에서 다른 묶음 `tpl` 허용, 순환은 오류 |
| TP7 | `tpl`은 **작성용** — `action.csv`의 런타임 행동이 아님 (아이템 사용 행동 `use`와 다름, 5.4 IA). `data/`에는 펼친 행만 남고, 파이썬이 펼친 결과를 보고서로 출력 |
| TP8 | 모든 NPC·이벤트가 공유하는 공용 라이브러리. `#` 주석 행으로 묶음 구분 |
| TP9 | **예약 label `_after`** = 묶음을 펼친 **바로 다음 행** (묶음 밖). 묶음 안 `next`·`else`·`fail`과 `tpl` 행의 값(`quit=_after`)에 씀 → 갈래가 여럿인 묶음이 끝에서 한곳으로 모임. 루틴 시트에는 쓰지 않음 |

| 파이썬 검증 | 결과 |
|---|---|
| 묶음 이름 중복 / `tpl`로 부른 묶음이 없음 | 오류 |
| 본문 `{x}`가 `params`에 없음 (예약 이름 제외) / `tpl` 행에서 값 누락·없는 이름 | 오류 |
| 묶음 안 `on_` label | 오류 (처리 구간은 루틴 시트에만) |
| `_after`를 쓴 묶음이 루틴의 마지막 행에서 펼쳐짐 (다음 행 없음) / 루틴 시트에 `_after` | 오류 (TP9) |
| 펼친 뒤 `user`(npc/event) 불일치 | 오류 |
| 행이 없는 묶음 | 경고 |

### 4.17 스탯·관계 — `stat.csv` / `npc_stat.csv` / `relation.csv` ✅
- 사람의 **수치·감정**은 독립 변수(`variable.csv`)와 분리해 세 장으로 관리. **모두 `int`** (같음 비교·문턱값·저장 변환에서 `float` 오차 없음. 세밀함이 필요하면 범위를 넓힘)

| 시트 | 내용 | 형식 |
|---|---|---|
| `stat.csv` | 스탯·관계의 **종류 정의** (`kind` = `stat` / `relation`, 범위, 기본값) | 행 = 종류 |
| `npc_stat.csv` | NPC별 **개인 스탯 초기값** | 행 = 캐릭터, 열 = 스탯. 빈 칸 = 기본값 |
| `relation.csv` | **관계 초기값** (`from` → `to`, 방향 있음) + 관계 **종류** `tie` | 기본값과 다른 쌍만 |

**종류 — `stat.csv`** (종류·이름·범위·기본값·그룹은 CSV가 기준)

```
id, kind, group, name, min, max, default, phil_wake, phil_cap, name_eng, _desc
```

| `kind` | 뜻 | 예 |
|---|---|---|
| `stat` | 개인 스탯. `group` = `mind` `body` `combat` `skill` `asset` (5.2 그룹 표) | `mood`, `anger`, `health`, `attack`, `dexterity`, `money` |
| `relation` | 관계 A → B. `group` = `none` | `affinity` 호감도 · `love` 연애감정 · `kill` 살의 · `trust` 신뢰 · `jealousy` 질투 · `fear` 두려움 |

- 범위 원칙: 반대 방향이 의미 있는 값(기분·호감도)만 −100~100
- 범위를 넘으면 **자동으로 잘림**

**관계 종류 — `tie`** ✅ (TI1~TI6)

| # | 규칙 |
|---|---|
| TI1 | `relation.csv`에 `tie` 컬럼 = **`from` 입장에서 본 관계** |
| TI2 | `spouse` 배우자 · `fiance` 약혼 · `lover` 연인 · `ex` 옛 연인 · `parent` 부모 · `child` 자녀 · `sibling` 형제 · `friend` 친구 · `boss` 상사 · `staff` 부하 · `colleague` 동료 · `teacher` 스승 · `student` 제자 |
| TI3 | **짝 검사**: `spouse`·`fiance`·`lover`·`ex`·`sibling`·`friend`·`colleague`는 반대쪽도 같음 / `parent`↔`child` / `boss`↔`staff` / `teacher`↔`student` → 맞지 않으면 파이썬 오류. `to` = `phil`인 행은 반대쪽이 없으므로 제외 (RS6) |
| TI4 | 수치 없이 종류만 있는 행도 허용 |
| TI5 | 조건식 `tie(a, b)` (예: `tie(maria, tommy) == parent`) |
| TI6 | 종류는 루프 안에서 **바뀌지 않음** (사실 정보). 약혼 파기 같은 사건은 그날 변수로 |

- `relation.csv`의 `from`은 NPC만, `to`는 필 포함 모든 캐릭터. `npc_stat.csv`에는 필도 포함 (조건식용: 취기·피로 등)

**사용**

| 용도 | 표기 | 예 |
|---|---|---|
| 스탯 읽기 | `id.스탯` | `bruce.anger >= 70` |
| 관계 읽기 | `rel(from, to, 종류)` | `rel(rita, phil, love) >= 50` |
| 바꾸기 | `set` — `target`에 값, `param`에 새 값 | `target: self.anger` / `param: +10` |

- 스탯 이름은 상태값(4.5)과 겹치면 안 됨 (파이썬 검사)

**규칙 ✅**

| # | 규칙 |
|---|---|
| RS1 | NPC의 스탯·관계는 **루프마다 초기화** (루프를 기억하는 건 필뿐). **필의 스탯은 기본값을 남기고**, 깨어날 때 `stat.csv`의 `phil_wake`로 조정 (아래 "필이 깨어날 때"). NPC → 필 관계도 초기화 |
| RS2 | NPC `set`은 **자기 스탯(`self.*`)과 자기에게서 나가는 관계(`rel(self, x, …)`)만** 변경 → 감정 변화의 원인을 그 NPC 시트에서 추적 가능 |
| RS3 | 다른 사람의 감정 변화는 **대화 효과**(`talk` 노드 종료 시, 7.3)·공동 행동·플레이어 개입이 담당 |
| RS4 | `param`이 **`+`/`-`로 시작하면 변화량** → 같은 분의 여러 변화는 **합산** (순서 무관). 그 외는 덮어쓰기 (TR13-3 순서) |
| RS5 | 필에게 수치를 보여 줄지는 UI 단계에서 |
| RS6 | **필 → NPC 관계는 두지 않음** — 필의 감정은 플레이어가 정함. `relation.csv`의 `from`에 `phil` 금지 (파이썬 오류). 필의 변화는 필의 스탯과 `mem`으로 (예: `mem.rita_fail`, `mem.barney_tries`) |

**필이 깨어날 때 — `phil_wake`** ✅
- 필의 스탯 기본값은 루프를 넘어 남는다. 장착 보너스는 아이템과 함께 사라지므로 **기본값만** 저장
- `stat.csv`의 `phil_wake` 칸 = **조정 목록** (` / `로 나열, PA2 표기)

| 항목 | 의미 |
|---|---|
| (빈칸) | 그대로 유지 |
| `reset` | `default`로 초기화 (다른 항목과 섞으면 오류) |
| `+N` / `-N` | 항상 변화 |
| `조건 ? +N` | 조건이 참일 때만 변화 |
| `~N` | **기본값 쪽으로 N만큼 돌아옴** (기본값을 넘지 않음, GR6) |

- `end.` 값 (확정은 6.1 LE) — **지난 루프가 끝난 결과**. `phil_wake`뿐 아니라 다음 루프 동안 **어느 조건식에서나** 읽을 수 있음 (깨어날 때 반응 6.3 WK6, 대화·트리거 등). 다음 루프가 끝나면 새 값으로 바뀜

| 값 | 의미 |
|---|---|
| `end.reason` | `none`(첫 루프) · `rewound`(책갈피를 불러와 포기, 6.4) · `died`(사고·싸움 등 사망 `situation`) · `suicide`(스스로 고른 죽음, 6.1 SD) · `slept`(`30:00`에 자는 중) · `passed_out`(`30:00`에 기절·`situation` 중) · `stayed_up`(`30:00`에 깨어 있음) |
| `end.time` | 끝난 시각 (사망이 아니면 항상 `day_end`) |
| `end.sleep` | 이번 루프에서 잔 시간 합계 (분) |
| `end.ending` | 엔딩이 난 루프면 그 엔딩 id, 아니면 빈 값 (6.5 ED6) |
| `end.스탯` | 루프가 끝난 순간 필의 최종값 |
| 첫 루프 | 지난 루프가 없음 → `end.reason` = **`none`**, `end.time` = `06:00`, `end.sleep` = 0, `end.스탯` = 기본값 |
- 모든 행을 **같은 `end` 값으로 판정 → 한꺼번에 적용**, 변화량 합산 (RS4) → 행 순서 무관. 결과는 min~max로 자름
- 한 원인이 여러 스탯에 퍼지면 **각 스탯 행에 나눠** 적음 (그 스탯이 언제 바뀌는지 한 행에서 보이게)
- 몸 그룹(`health`·`drunk`·`fatigue`)·`alert`·`money`는 `reset` (6.2 표와 같음, 값은 `stat.csv`)

- 예: `mood` = `~10 / end.reason == died ? -20 / end.drunk >= cfg.drunk_heavy_min ? +5` → 기본값 쪽으로 10 돌아오고, 죽었으면 −20, 많이 취했으면 +5 (현재 값은 `stat.csv`)

- 파이썬 검사: 없는 `end.` 값, `reset`과 다른 항목이 섞임 → 오류

**성장 밸런스 (GR)** ✅ — 모든 스탯이 100이 되는 문제 / 마음 스탯이 한쪽으로 쌓이는 문제

| # | 규칙 |
|---|---|
| GR1 | 필 기본값이 **오르는** 변화 중 `combat`·`skill` 그룹에만 성장 규칙(GR2·GR3) 적용. 내려가는 변화는 제한 없음 |
| GR2 | **루프당 성장 한도**: 스탯마다 한 루프에 최대 +`grow_cap_per_loop`. 넘으면 효과 없음 + "오늘은 더 늘지 않는다" (하루 시간·피로에 이은 세 번째 제한 → 여러 루프에 걸쳐 성장) |
| GR3 | **상한 `phil_cap`** (`stat.csv`): 필 기본값의 최대. 표기 `60 / mem.maria_student ? 80` → **참인 것 중 가장 큰 값**, 비우면 `max`. **이야기(스승·배움)로 상한이 열림** |
| GR4 | UI: 스탯 화면에 `값 / 상한`과 오늘 성장량 `+2/3`. 상한에 막히면 힌트 ("더 배우려면 누군가 가르쳐 줘야 할 것 같다") |
| GR5 | 책갈피 재현 구간의 성장은 다시 더하지 않음 (BM4). 루프당 한도는 새 루프 기준으로 다시 셈 |
| GR6 | `phil_wake`의 **`~N`** = 기본값 쪽으로 N만큼 회복 (넘어가지 않음) → 매일 아침 조금씩 회복, 큰 사건의 흔적은 남음 |
| GR7 | `mind` 그룹은 `~N`으로 회복 (`alert`만 `reset`). 회복량은 `stat.csv` |
| GR8 | 한 스탯 안에서 `~N`과 `±N`이 함께 있으면 **회복 먼저 → 변화 더하기** (행 사이의 "순서 무관" RS4는 그대로) |
| GR9 | 파이썬 검사: `phil_cap`이 `default`보다 작음 · `max`보다 큼 → 오류 / 정의 안 된 `mem` → 오류 / `~N`을 `combat`·`skill`·`body`에 씀 → 경고 |

- `phil_cap` 현재 값은 `stat.csv` — `piano`는 `mem.maria_student`, `sculpt`는 `mem.debbie_student`로 상한이 열림 (plan.md 8.4). `combat` 상한을 여는 이야기는 미정 (plan.md 11장)
- 감각 (현재 값 기준): 기본 30 → 60까지 루프당 +3이면 약 10루프, 상한이 열린 뒤 90까지 다시 약 10루프 → **스승을 찾는 것이 진행 목표**
- 상수: `grow_cap_per_loop` / 변수: `maria_student` · `debbie_student` (`mem`)

**경계**: `stat`·`relation` = 사람의 수치 / `variable.csv` = 사건·세상의 사실 (`ned_knocked_out`, `blizzard`, `mem.…`)

### 4.18 독립 변수 — `variable.csv` ✅
- 사건·세상의 사실과 **필의 기억**만 담는다 (사람의 수치는 4.17)
- 파일: `csv_edited/variable.csv`
- **용어**: 그날 변수 = scope `loop` (매 루프 초기화) · 기억 = scope `mem`. 조건식에 그냥 쓴 `loop`는 범위가 아니라 **루프 횟수** (4.5)

| `scope` | 의미 | 조건식 | 초기화 | 쓰는 주체 |
|---|---|---|---|---|
| `loop` | 세상의 사실·사건 | `ned_knocked_out` | **매 루프** | NPC `set`, 대화 효과, 플레이어 개입, 레일 `effect`(6.6), 엔진 내장(`bookmark_saved` 등) |
| `mem` | **필의 기억** | `mem.nancy_info` | **게임 전체 유지** | 대화(들은 순간, 7.4), 플레이어 개입, 레일 `effect`(6.6), 필의 아이템 사용(5.4 `use_effect`), 엔진 내장 — **NPC `set` 금지** |

| 키 | 타입 | 설명 |
|---|---|---|
| `id` | string | snake_case, `.` 금지, 주어·사건을 앞에 (`ned_…`). `mem` 접두사 없이 적고 `scope`로 구분. `loop`·`mem` 사이 id 중복 금지. **같은 사건이 그날 변수와 `mem`을 둘 다 남기면 `mem`이 기본 이름, 그날 변수에 `_today`** (예: `mem.claire_stays` / `claire_stays_today`) |
| `type` | enum: `bool` `int` | 수치 또는 참·거짓만. 단계가 있는 사건은 `int` (예: `fire_stage` 0~3) |
| `min` `max` | int | `int` 범위 (넘으면 잘림), 비우면 제한 없음 |
| `default` | | 시작 값 — **필수** |
| `scope` | enum: `loop` `mem` | |
| `_desc` | 메모 | |

- `loop`(루프 횟수)·`time`은 내장 값 → 테이블에 없음
- 변화량 표기(`+1`)와 같은 분 합산은 4.17 RS4 그대로

| 검사·보고 | 결과 |
|---|---|
| 정의 안 된 변수 / `mem.` 표기 불일치 | 오류 |
| `set` 값 타입 불일치 | 오류 |
| NPC `set`이 `mem`을 씀 | 오류 |
| 아무도 쓰지 않음 / 아무도 읽지 않음 | 경고 |
| 변수·스탯·관계별 쓰는 곳·읽는 곳 목록 | 보고서 (나비효과 추적) |
| 값이 바뀐 시각과 원인 (`10:20 ned_knocked_out = TRUE (npc_015 12행)`) | 개발용 **실행 로그** |

---

## 5. 플레이어 행동·전투·아이템

### 5.1 플레이어 조작 방향 — 혼합형(B안) ✅
3인칭 3D 액션 RPG처럼 즐길 수 있게, **입력은 실시간 · 결과는 사건**으로 나눈다.

- **원칙**: 3D 층(Godot)이 실시간으로 "맞았다·집었다·열었다"를 판정 → 그 순간 **사건 하나**(`acted(punch, ned)`)로 로직에 넘김 → 결과(스탯·관계·트리거)는 로직이 테이블대로 결정
  - 결정성 = **같은 사건이 같은 분에 오면 같은 결과**. 플레이어 실력(맞힘·빗나감)은 입력이므로 결정성을 깨지 않음
  - 분 중간에 일어난 사건은 그 분에 모아 두고, 다음 분 시작에 반영 (4.12 TR13 스냅샷과 같음)

| 층 | 내용 | 로직이 보는 것 |
|---|---|---|
| ① 자유 이동 | 달리기·점프·오르기·구르기 (실시간) | 장소가 바뀌는 순간만 |
| ② 상황 상호작용 | 대상 근처에서 버튼 안내 → 대화·엿듣기·줍기·문 열기·건네기 | 행동 사건 / 가능 여부는 `cond` |
| ③ 액션 동작 | 때리기·밀치기·잡기·던지기 (실시간 입력 + 타격 판정) | 맞은 순간의 사건 |
| ④ 상황 (`situation`) | 넘어짐·기절·체포·추락사 — 조작을 빼앗음 | 애니메이션·컷신 후 시간 경과 |

- **맞은 NPC의 반응**: 즉각적인 움찔·넘어짐 = 3D 연출 / 그다음 행동(도망·신고·반격) = 다음 분의 **트리거**
- **전투는 가볍게**: 공격·방어·회피만 쓰는 간단한 실시간 전투. 싸울지 도망갈지는 NPC의 **호전성**으로 결정 (5.2)
- **성장 = 루프를 넘어 남는 것**: 레벨 대신 ① **필의 스탯**(기본값이 남음, 4.17 `phil_wake`) — 예: 샌드백 치기 → `phil.attack +1` ② **`mem`** — 스탯으로 나타내기 어려운 지식 (`mem.heimlich_known`, `mem.nancy_info`). `cond` 문턱으로 새 행동·대화 선택지가 열림 / 피아노·얼음 조각(영화의 기술)은 스승이 상한을 여는 **능력 스탯** `piano`·`sculpt` (5.2)
- **상호작용 선택 — 한 대상에 행동이 여럿일 때** ✅
  - 짧게 누르기 = **대표 행동** 즉시 실행 / 길게 누르기 = **원형 메뉴**에서 고름. 안내 표시는 `[E] 대화  +2` (대표 + 나머지 개수)
  - 대표 = `player_action.csv`의 `priority`(int, 높을수록 대표, 같으면 행 순서). 내장 행동: 대화 `prio_talk` / 거래 `prio_trade` / 훔치기 `prio_steal` (5.4)
  - 원형 메뉴가 열려 있는 동안 게임 시간 정지 (대화와 같음)
  - 근처 대상이 여럿이면 필이 **바라보는 방향에서 가장 가까운** 하나
  - `cond`가 거짓인 행동은 숨김. `cond`가 참이어도 **`locked`의 조건 중 하나가 참이면 회색** — 누르면 그 조건의 필 혼잣말 bark (예: "자물쇠 따기" 손재주 부족 → 성장 목표가 보임). `cond` = 보이는 상황 · `locked` = 능력·지식으로 막는 조건. 무엇을 숨기고 무엇을 회색으로 할지는 7.7 "선택지 조건"의 원칙과 같음
  - **해 보지만 실패하는 행동**(손재주 미달 연습·취한 다트)은 행을 둘로 나눔: 성공 행 + 실패 행(`_clumsy`·`_drunk`, 같은 이름, 효과 없이 시간만 쓰고 필 혼잣말). `cond`로 둘 중 하나만 보임 (효과 문법에 조건을 두지 않음)

**플레이어 행동 테이블 — `player_action.csv`** ✅
| # | 규칙 |
|---|---|
| PA1 | 컬럼 `id, kind, name, target, item, cond, minutes, until, effect, damage, bark, react_anim, anim, range, priority, locked, journal, witness, ends_loop, _note` / `kind` = `interact`(버튼, ②) · `strike`(타격 판정, ③) · `situation`(조작을 빼앗음, ④ — NPC의 `execute`가 발동) / `target` = `character`·`place`·`item`·`container`·`none` / `damage` = TRUE면 맞았을 때 CB5 피해 공식으로 건강 감소 (건강 피해는 `effect`에 쓰지 않음) / `until` = 끝 시각 `HH:MM` (PA5) / `bark` = 대상의 반응 대사, 필의 혼잣말이면 `bk001_*` (말하는 사람은 시트 번호, 7.8 ID4) / `locked` = 회색 조건 `조건 ? bark id`를 ` / `로 나열 (bark는 생략 가능, 하나라도 참이면 회색, 비우면 회색 없음) / `react_anim` = 대상의 즉각 반응 (연출) / `range` = 버튼 안내 거리(m, 비우면 `interact_range`, 연출) / `ends_loop` = 루프를 끝냄: `died`(`situation`만, 사고) · `suicide`(`interact`만, 스스로 고름) (6.1 LE3·SD1) / `witness` = 목격 판정 `none`(비움)·`stealth`(은신 판정)·`always`(같은 장소 모두 봄) (5.5 WT) / `item` = 이 아이템을 가졌을 때만 가능, 소지품 화면 [사용] 아래에도 나옴 (6.1 SD4) |
| PA2 | `effect` = 한 칸에 ` / `로 나열. **문법**: `대상 = 값`(덮어쓰기) / `대상 +식`·`대상 -식`(변화량, RS4) — `set`이라고 쓰지 않고, 부호와 값은 붙여 씀. 값 자리에는 숫자 또는 `cfg.이름` (`rel(target, phil, fear) +10 / target.anger +cfg.caught_anger / radio_silenced = TRUE`). 대화 효과도 같은 표기. 플레이어 행동은 남의 스탯을 바꿀 수 있음 (RS3) |
| PA3 | `acted(행동, 대상)` / `acted(행동)` = 일어난 **다음 1분 동안만** 참 → 트리거는 한 번 반응 |
| PA4 | `interact` = 3D `range` 안 **그리고** `cond` 참일 때 안내 / `strike` = 언제든 휘두르고, 맞혔을 때만 사건. `cond`는 "이 대상에게 효과가 있는가" |
| PA5 | `strike`는 `minutes` 0. `interact`·`situation`은 `minutes`만큼 경과 — **`until`이 있으면 언제 시작하든 그 시각에 끝남** (`minutes` 대신, 루틴 노드 `end`와 같은 생각 4.7. 예: 파티 연주 `play_piano` 19:50), 대상 노드는 `player_talk` 규칙 (absorb·pause). 대상이 `block` 노드면 `interact` 불가(거절 bark), `strike`는 맞으면 인정 |
| PA6 | 연타 = 맞을 때마다 효과 적용, 같은 분은 합산(RS4) 후 min~max로 자름. `acted`는 그 분 한 번 |
| PA7 | NPC의 반격은 `fight` 노드가 담당 (5.2). `execute punched` 등 상황은 전투 결과·트리거 연출에만 |
| PA8 | `journal`에 `{target}` 자리 표시. `bark`도 `{target}` 치환 (`{target}_hit` → 대상 번호로 `bk006_hit`, 7.8 ID4), 없으면 생략 + 파이썬 경고 |

- 반응 순서: 효과 적용 → 대상 `bark` → 다음 분 트리거 판정
- 대화·엿듣기는 내장(7장)이라 테이블에 넣지 않음 (대표 순위 `prio_talk`). 거래·훔치기·몰래 넣기는 내장 교환 화면 (5.4). 줍기·떨어뜨리기는 아이템 행동에서
- **살펴보기** (보고 얻는 기억) ✅ — 세 갈래: ① **들고 읽는 물건** = 아이템 사용 `use_effect` (예: 시집 `poem_book` → `mem.read_poems = TRUE`, 5.4) ② **그 자리에서 살펴보는 것** = player_action `interact` 행 `examine_{대상}` + 효과 `mem.x = TRUE` — 물건은 그 자리에 둔 **아이템**(`target = item`), 금고 같은 보관함은 `target = container` ③ **장면을 보고 들음** = 그 장면 노드의 `overhear_id` 대사(`ov`)의 `mem` 칸 (말풍선으로 들어도 같은 공간이면 들은 것, 7.2 OH1) / 대화 안에서 본 것은 대화의 `mem` 칸 그대로

```
id      | kind      | target    | cond                | minutes | effect                                          | bark         | react_anim | anim
punch   | strike    | character |                     | 0       | rel(target, phil, fear) +10 / target.anger +10  | {target}_hit | hit        | punch   ← 건강 피해는 damage = TRUE (CB5)
pick_lock | interact | place    | target.state == locked | 5 | target.state = open                             |              |            | crouch
arrest  | situation | none      |                     | 10      | phil.place = police_station_cell                        |              |            |
```

- 시간 비율 → 5.3

### 5.2 전투·스탯·장착 ✅
**스탯 구성** — `stat.csv`에 `group` 컬럼

| group | 스탯 |
|---|---|
| `mind` 마음 | `mood` 기분, `anger` 분노, `curiosity` 호기심, `courage` 용기, `aggression` 호전성, `alert` 경계 (5.4) |
| `body` 몸 | `health` 건강, `drunk` 취기, `fatigue` 피로 |
| `combat` 전투 | `attack` 공격력, `defense` 방어력, `agility` 민첩 |
| `skill` 능력 | `dexterity` 손재주, `speed` 이동속도, `speech` 화술, `perception` 관찰력, `stealth` 은신, `charm` 매력, `strength` 힘, `piano` 피아노, `sculpt` 얼음 조각 |
| `asset` 재산 | `money` 소지금 (5.4 MO3) |

- 능력 쓰임: 손재주 = 자물쇠 따기·소매치기 + 피아노·얼음 조각 진도의 문턱 / 피아노·얼음 조각 = 스승의 제자가 되면 상한이 열리는 기술 (plan.md 8.4) / 화술 = 대화 선택지 (기르기: 말하기 연습 `practice_speech` · 정장 `suit` +10, plan.md 8.4) / 관찰력 = 숨은 단서·아이템, 엿듣기 거리 / 은신 = 훔치기·엿듣기 들키지 않음 (기르기: 돈가방 털기 성공마다 +`cfg.rob_stealth_gain` · 어두운 외투 `dark_coat` +10, plan.md 8.3·8.4) / 매력 = 호감도 상승량·첫인상 / 힘 = 밀치기·문 부수기·옮기기
- **기르는 법** (2026-12-17): 지금 기르는 법이 있는 스탯 = 힘(운동)·화술(말하기 연습)·손재주(다트)·피아노·얼음 조각(연습)·은신(돈가방 털기 성공). 나머지(이동속도·민첩·공격력·방어력·관찰력·매력)는 **장비·상태로만** 바뀜 — **스탯 성장은 추후 추가될 수 있음** (`phil_cap` 60은 그때를 위해 둠). 기를 수 없는 스탯을 이야기 문턱에 쓰면 장비로 닿는지 확인 (예: 낸시 병원 대화 `tk015_work` 칭찬 `cfg.nancy_praise_charm_min` 40 = 정장 +15로만, plan.md 9.3)
- **빠른 걸음은 운동화로만** (의도): 이동속도 처음 50 · 상한 60 < 빠름 `speed_fast` 70 → 운동화 +25(75)로만 빠름 (돈가방 보상). 피곤함(−20)이면 30 = 느림. 완벽한 하루는 처음 속도로 가능 (plan.md 10.1)
- **판정은 주사위가 아닌 문턱**(`cond`) → 결정적. `locked`로 "손재주 부족" 회색 표시 (5.1)

**CB1 전투 진입**
- ① **기본 반응 = 최종 호전성**: 필의 `strike`에 맞았을 때 — **`fight_min` 이상 `fight`** / **`flee_min` 이상 `flee`** / **그 미만 `cower`**
  - 내장 반응이며 `call` 방식(priority `react_priority`). 같은 사건에 반응하는 트리거가 priority가 더 높으면 트리거가 이김
  - `flee` = 다른 장소로 이동 (목적지는 `place_link`와 함께, 임시로 `home`) / `cower` = 그 자리에서 `cower_minutes`분 웅크림 / 끝나면 `return` 규칙으로 복귀
- ② 트리거로 덮어쓰기 / ③ NPC가 먼저 싸움을 걸 수 있음 (예: `ned.anger >= 80` → `fight phil`)
- 호전성은 `set`(RS2)·대화·공동 행동·플레이어 행동(RS3)으로 바뀜 → 나비효과 (예: 아침에 네드를 놀림 → 호전성↑ → 오후에 맞섬)

**CB2 `fight` 행동** (`action.csv`, 분류 `combat`)
- 대상 = `phil`만 (CB10) / 상태값 `fighting` (`.fighting` = 상대 id) / duration 허용 = 최대 전투 시간 / 플레이어 말걸기 `block`
- 진행 중 실패 `lost`(짐)·`fled`(상대가 도망)·`timeout` / 이기면 `next`, 지면 `fail`. 처리 구간 안에서 쓰고 `return`으로 복귀

**CB3 조작** — 공격(버튼) / 방어(누르는 동안, 이동 느려짐) / 회피(구르기). NPC AI = `ai_attack_sec`초 간격 공격·`ai_guard_pct`% 확률 방어 (민첩으로 보정). 스태미나·콤보 없음
- AI 확률은 루프마다 고정 시드 → 같은 입력이면 같은 결과
- **합 단위** (2026-12-19 G6d): 로직은 한 합 = `ai_attack_sec`초 (1분 = 60 ÷ `ai_attack_sec`합). 매 합 필은 공격·방어·회피·가만히 중 하나, NPC는 공격 또는 방어(`ai_guard_pct` + (NPC 민첩 − 필 민첩) ÷ 2). 필이 고르지 않은 합은 가만히 → 텍스트(버튼 한 번 = 한 합)·3D(실제 시간)·재현이 같은 결과

**CB4 최종값 = 기본값 + 장착 보너스 합 + 상태 보정 합 → min~max로 자름** (모든 스탯 공통)
- 기본값 = `npc_stat.csv` / 읽으면 최종값, `set`은 기본값을 바꿈
- **장착 슬롯 5개**: `weapon`(방망이·우산) / `hand`(장갑) / `head`(모자·안경) / `body`(코트·조끼·정장) / `foot`(운동화·구두)
- `item.csv`의 보너스 = **한 칸에 PA2 표기** (`attack +15 / agility -5`) → 스탯이 늘어도 컬럼 추가 없음. `body` 그룹 스탯(건강·취기·피로)에는 보너스 금지
- **상태 보정 = `stat_mod.csv`** (`id, cond, bonus, name, _note`). `cond`의 `self` = 판정 대상. 모든 인물에 공통
  - 예: `drunk_mod`(취함) → 공격↑·방어↓·호전성↑·화술↓·경계↓·관찰력↓ / `tired_mod`(피곤) → 민첩↓·이동속도↓ (값은 CSV)

**CB5 피해 공식** (정수) — `피해 = max(1, 최종 공격력 − 최종 방어력 ÷ def_div)` / 방어 중 = 피해 ÷ `guard_div` (버림, 0 가능)
- 필의 스탯은 루프를 넘어 남음 (4.17 `phil_wake`) → 훈련으로 직접 성장

**CB6 종료** — 결과는 NPC의 `fight` 노드 기준
| 상황 | NPC 노드 결과 |
|---|---|
| NPC 건강 0 → 기절 (NPC 쪽은 트리거로 처리, 예: `self.health == 0` → `on_knocked_out` → `set ned_knocked_out`) | `lost` → `fail` |
| NPC 건강 `surrender_health` 이하 + 최종 용기 `surrender_courage` 미만 → 항복 | `lost` → `fail` |
| 필 건강 0 → `execute punched`(필 기절) | 성공 → `next` |
| 필이 장소를 벗어나거나 `flee_distance`(m) 밖 | `fled` → `fail` |
| duration 초과 / 다른 트리거가 끊음 (예: 프랭크 개입) | `timeout` → `fail` / 끊김 |

**CB7 전투 중 시계** — 로직 시계를 `combat_clock_pct`%로 느리게. 모든 대상에 똑같이 적용 → 결정성 유지

**CB8 표시** — 체력 바는 맞는 즉시 줄어듦 / 로직 반영은 다음 분 시작 (TR13)

**CB9 주변 반응** — 목격 트리거는 **`saw(a, 행동)`으로 통일** (5.5 WT8): 예: 프랭크 `saw(frank, punch)` → `on_stop_fight` → 제압 → `execute arrest`. "지금 싸우는 중인가"는 `fighting(a)`·`.fighting` 그대로 (예: `fighting(phil) && frank.place == phil.place` → 말리러 감)

**CB10 범위** — 실시간 전투는 **필이 한쪽일 때만**. NPC끼리의 싸움은 결과가 정해진 `scene`·공동 행동으로. 무기 보너스는 아이템으로

**MV 이동속도 → NPC 로직 이동 시간** (단계만 둠, 루틴 작성자가 예측하기 쉽게)
| 최종 `speed` | 이동 시간 |
|---|---|
| `speed_fast` 이상 | × `speed_fast_pct`% (올림) |
| 그 사이 | 그대로 |
| `speed_slow` 이하 | × `speed_slow_pct`% (올림) |

- 예: 네드에게 운동화 → 5분 일찍 도착 (나비효과). 시간이 달라지는 경우는 파이썬 보고서에 표시 / 필은 3D 걷기 속도에 반영

**V 장착 3D 표시**
| # | 규칙 |
|---|---|
| EQ1 | 장착 아이템은 필·NPC 모두 **3D 모델에 보임**. 소지품에만 있으면 안 보임 |
| EQ2 | `weapon`·`hand`·`head` = 뼈에 붙임 (`BoneAttachment3D`) / `body`·`foot` = 옷 메시 교체 |
| EQ3 | `item.csv`에 `model`(Godot 씬 경로)·`attach`(뼈 이름, 비우면 슬롯 기본: `weapon` → 오른손, `head` → 머리) |
| EQ4 | 장착이 바뀌면 3D도 즉시. NPC는 로직의 `equip` 결과를 따름 |
| EQ5 | 화면 밖 NPC는 로직 값만 → 3D 캐릭터 생성 시 현재 장착 적용 (4.4) |
| EQ6 | 바닥에 떨어진 아이템 = 줍기 오브젝트. 위치 규칙은 4.14 SP8 |
| EQ7 | 표시는 연출 전용 → 모델이 없거나 늦어도 판정 영향 없음. 모델 없음 = 파이썬 경고 |

**필과 NPC의 아이템 규칙 차이** — 스탯 계산은 공통 / 장착: 필은 소지품 화면(전투 중 금지), NPC는 처음 장착(`item_init.csv`)·루틴·트리거의 `equip` / NPC는 받은 아이템을 소지만 하고 장착은 트리거로 / 소지 한도는 필만 (5.4) / 훔치기는 필만 (NPC는 루틴에 쓴 경우만)

### 5.3 시간 비율 ✅
| # | 규칙 |
|---|---|
| TS1 | **게임 1분 = 실제 `sec_per_min`초** (하루 1,440분 × `sec_per_min` = 실제 플레이 길이, 잠·기다리기로 더 짧아짐). 테스트로 조정 |
| TS2 | CSV에는 항상 **게임 분**만 씀 (실제 초 금지) → 비율을 바꿔도 루틴·대화·이동 시간과 결정성은 그대로 |
| TS3 | 상황별 시계 속도: 평소 ×1 / 전투 `combat_clock_pct`% (CB7) / 대화·원형 메뉴·소지품 화면 = 정지 / 기다리기 = 빨리 감기 × `fast_forward_mul` / **잠자기 = 고른 시간만큼 한 번에 경과** (SL4). 로직은 분만 세므로 결과 동일 |
| TS4 | **기다리기**: 벤치·의자에서 "○시까지 기다리기" → 빨리 감기. NPC 로직은 정상 진행, 트리거가 필을 부르면(난입 등) 자동으로 멈춤 → 아는 구간을 건너뛰어 반복 피로를 줄임 |
| TS5 | 이동 시간 = 3D 거리에서 자동 계산 + 확정 컬럼 `fixed` → 3.2 `place_link`. NPC의 3D 걷는 속도 = 거리 ÷ (분 × 비율) |
| TS6 | 말풍선은 대화 노드 시간에 고르게 배치 (7.3). 한 줄이 `bubble_min_sec`초 미만이면 파이썬 경고 |

### 5.4 아이템·거래·훔치기 ✅
**아이템 테이블 — `item.csv`**
| 컬럼 | 타입 | 설명 |
|---|---|---|
| `id` | string | 아이디 (1.3 — `character`·`event`·`place`와도 겹치지 않음) |
| `kind` | enum | **UI 분류만**: `equip` / `key` / `consume` / `story` / `misc` |
| `name` | string | 이름 |
| `slot` | enum | `weapon`·`hand`·`head`·`body`·`foot`·`none` |
| `bonus` | expr | 장착 보너스 (PA2 표기, `body`·`asset` 그룹 스탯 금지) |
| `key_for` | list:place\|container | 열 수 있는 장소·보관함 (3.1, BX5) |
| `stack` | int | 한 칸 최대 개수 |
| `price` | int | 기준 가격. 비우면 거래 불가 |
| `no_sell` | bool | 필이 팔 수 없음 → 몰래 넣기로만 NPC에게 넘김 |
| `no_keep` | bool | `persist` 보관함에 넣을 수 없음 (그 루프에서만 의미 있는 이야기 아이템, PB6) |
| `alert_cost` | int | 훔치기·몰래 넣기 때 경계가 오르는 양 |
| `use_effect` / `use_minutes` / `use_anim` | expr / int / string | 사용 효과 (`self` = 사용한 사람, `mem` 변경은 필이 쓸 때만) · 시간 · 동작 |
| `model` / `attach` / `icon` | string | 3D 모델 · 붙일 뼈 · 아이콘 (EQ3) |
| `name_eng` / `_desc` | string | 영문 이름 / 설명 |

- **기능은 채워진 컬럼이 결정**: `slot` → 장착 / `key_for` → 열쇠 / `use_effect` → 사용 / `price` → 거래. `kind`는 소지품 탭 분류
- 파이썬 검사: `equip`인데 `slot` = `none` → 경고 / `key`인데 `key_for` 빔 → 오류 / `bonus`에 `body`·`asset` 스탯 → 오류

**화폐** ✅
| # | 규칙 |
|---|---|
| MO1 | 데이터 금액은 **정수 1 = 1,000원** (조건식도 숫자만: `phil.money >= 5`) |
| MO2 | 표시는 언어별: 한국어 `{n},000원` (3 → 3,000원) / 영어 `${n}` (3 → $3). 형식은 다국어 문자열에서 (8장) |
| MO3 | 소지금 = `money` 스탯 (`group` `asset`, 0~99999), 인물별 처음 금액은 `npc_stat.csv` |
| MO4 | 필의 소지금은 **매 루프 초기화** (`phil_wake` = `reset`) |
| MO5 | 돈 주고받기도 효과 표기 (뇌물: `phil.money -5 / target.money +5 / rel(target, phil, trust) +10`) |

**상점 — `shop.csv` + `shop_item.csv`** ✅ (상점과 상품을 나눔 → 판매자·영업 조건을 한 곳에서 관리)

```
shop.csv       id, place, seller, cond, closed_talk, price_pct, name, name_eng, _note   ← 상점 하나 = 한 행
shop_item.csv  shop, item, price, stock, cond, _note                                     ← 상점 × 아이템 = 한 행
```
| # | 규칙 |
|---|---|
| SH1 | 상점 `id` = **`shop_{장소 id}`** (`shop_restaurant`, `shop_hospital`) |
| SH2 | 한 장소에 상점이 여럿이면 뒤에 이름을 붙임 (`shop_restaurant_souvenir`) |
| SH3 | 파이썬 검사: 접두어 뒤 장소 이름 ≠ `place` → 오류. 상점 `id`도 전역 중복 금지 (1.3) |
| SH4 | `seller` = 루틴 NPC 목록. **한 명이라도 그 장소에 있으면** 영업 |
| SH5 | 상품이 보이는 조건 = 상점 `cond` **그리고** 상품 `cond` |
| SH6 | 같은 장소에 상점 여러 개 가능 (판매자에 따라 보이는 상품이 나뉨) |
| SH7 | 상품 `price` 비우면 기준 가격 / `stock` 비우면 무한, 매 루프 초기화 |
| SH8 | **거래 인터랙션은 항상 가능** — 개인 소지품은 언제든 (TD6 신뢰 조건은 그대로). 상점 칸만 영업 조건을 따름 |
| SH9 | 거래 인터랙션을 누르면 **항상 교환 화면이 열림**. 판매자인데 상점 칸이 안 보이는 상황(영업 외·가게 밖)이면 상점 칸 자리에 **"영업 종료" + [협상하기] 버튼** (`closed_talk`가 비면 "영업 종료"만). [협상하기] → 교환 화면이 닫히고 협상 대화 시작 (시간은 계속 정지) |
| SH10 | 대화 결과: **성공 + 판매자가 가게에 있음** → 교환 화면이 다시 열리고 상점 칸 표시 (`price_pct` 적용) / **성공 + 가게 밖** → 트리거로 판매자가 가게로 이동, 가게에서 다시 거래하면 열림 / **실패** → 교환 화면으로 돌아감 (개인 거래는 계속 가능) |
| SH11 | 협상 결과는 **그날 변수**에 남기고 상점 `cond`에 넣음 (`… \|\| hospital_late_open`) → 따로 "상점 열기" 행동 없음 |
| SH12 | 루틴 변화는 **트리거**가 담당 (판매자가 가게로 이동·문 열기·필 기다리기) |
| SH13 | 상점 `price_pct` (식, 비우면 100) → 상품 가격에 곱함 (영업 외 할증) |
| SH14 | 협상 실패 → `acted(trade_closed, 대상)` → 트리거로 짜증 bark·관계 변화 가능 |

**예시: 밤 10시에 약이 급하게 필요함** (`csv_edited/shop.csv`·`shop_item.csv`·`variable.csv`·`dlg_012.csv`·`npc_012.csv`·`npc_012_trg.csv`에 반영)
```
id            | place    | seller     | cond                                                  | closed_talk      | price_pct
shop_hospital | hospital | fred|nancy | (time >= 09:00 && time < 18:00) || hospital_late_open | tk012_after_hours | hospital_late_open ? 150 : 100
```
1. 22:00 필이 프레드 집에서 프레드에게 거래 → 교환 화면 (프레드 개인 소지품 + "병원 (영업 종료) [협상하기]")
2. [협상하기] → `tk012_after_hours` 대화. 선택지: "급해요" (화술 `cfg.after_hours_speech_min` 미만이면 회색) / "돈을 더 드릴게요" (웃돈 `cfg.after_hours_tip`, 모자라면 회색) / "그냥 갈게요" (교환 화면으로 돌아감) — 성공 효과 `hospital_late_open = TRUE`
3. 프레드 트리거 `late_open` = `hospital_late_open` (협상 성공 — "급해요"·"돈을 더 드릴게요" 어느 쪽이든) → `on_open_hospital`: `move hospital` (병원은 종일 잠그지 않음 — 잠긴 곳이면 앞에 `unlock`) → `wait_until phil.place == hospital` (제한 60분, 안 오면 바로 `return`) → `stay` 20분 (판매자로 머묾) → `return`
4. 병원에서 프레드에게 거래 → 상점 칸이 열림, 약값 1.5배

**처음 소지품·배치 — `item_init.csv`** ✅
```
holder, item, count, equipped, spot, cond, _note
frank,           police_vest, 1, TRUE,  ,        ,            경찰 조끼 착용
park,            baseball_bat,1, FALSE, i_bench, ,            공원 벤치 옆
lodg_rm1,        glasses,     1, FALSE, ,        loop >= 3,   3번째 루프부터
box_piano_acad_lesson_shelf, poem_book,   1, FALSE, ,        ,            보관함 속
```
| # | 규칙 |
|---|---|
| IN1 | `holder` = 인물(소지품) / 장소(놓인 아이템) / 보관함(내용물). `id` 전역 중복 금지라 한 칸으로 구분 |
| IN2 | **매 루프 06:00에 모든 아이템을 이 표대로 되돌림** (거래·떨어뜨림·이동 모두). **유일한 예외 = `persist` 보관함** (내용물이 남음, PB1). 그 보관함의 행은 **게임 시작 때 한 번만** 배치 (PB4) |
| IN3 | `equipped` = TRUE는 인물만. 슬롯마다 하나, `slot` = `none` 아이템 장착 → 오류 |
| IN4 | `spot`은 장소일 때만 (`i_` spot, 비우면 `i_entry`, SP8). 보관함은 보관함 자체의 spot |
| IN5 | `cond`는 **루프 시작 때 한 번만** 판정 (결정성). 비우면 항상 배치 |
| IN6 | 필의 처음 소지품도 `holder` = `phil`로. **기본은 빈손** (예외: 자기 방 열쇠 `key_lodg_rm1`, KY4) (매일 같은 아침 · 아이템 모으기가 매 루프의 공략). 소지금은 `money` 스탯 |
| IN7 | 파이썬 검사: 없는 id·슬롯 겹침·`count` < 1 → 오류 / **잠긴 장소·보관함인데 열쇠가 어디에도 없음**(보관함은 `lock_level`도 없음) → 경고 (막다른 상태 방지) |

**보관함 — `container.csv`** ✅ (서랍·금고·책장처럼 장소 안의 물건 담는 곳)
```
id, place, spot, name, owner, lock_init, lock_level, capacity, persist, unlock_cond, model, name_eng, _note
box_hospital_cabinet,    hospital,       i_cabinet, 약장,        fred,  locked, 50, ,  FALSE, ,              , Medicine Cabinet,
box_police_station_desk, police_station, i_desk,    프랭크 책상, frank, locked, 70, ,  FALSE, ,              , Frank's Desk,
box_piano_acad_lesson_shelf, piano_acad_lesson, i_shelf,   마리아 책장, maria, open,     , ,  FALSE, ,              , Maria's Shelf,
box_lodg_rm1_safe,       lodg_rm1,       i_safe,    낡은 금고,   phil,  locked,   , 4, TRUE,  mem.safe_code, , Old Safe,
```
| # | 규칙 |
|---|---|
| BX1 | **보관함은 장소가 아님** — 사람이 들어갈 수 없고 `place_link`에 없음. 로직은 내용물과 잠금 상태만. 3D 위치 = `spot` (`i_`, SP8) → SP1 원칙 유지 |
| BX2 | `id`는 **`box_` 접두어**, 전역 중복 금지. 상태 `box_x.state` (`open`/`locked`), 내용물 `has(box_x, item)` |
| BX3 | `id` = **`box_{place}_{spot에서 i_를 뺀 이름}`** (`place` = police_station, `spot` = i_desk → `box_police_station_desk`) → 상점 `shop_{장소}_{이름}`·아이템 spot `i_`와 같은 모양. 주인은 `owner` 칸 (주인이 없거나 바뀌어도 id 그대로) |
| BX4 | 한 spot에 보관함 하나. 같은 장소에 같은 종류가 여럿이면 spot부터 다르게 (`i_desk_frank`, `i_desk_2`) / 파이썬 검사: 규칙과 다른 id·한 spot에 보관함 둘 → 오류 |
| BX5 | 열쇠: `item.csv` `key_for`에 보관함 id도 (`key_hospital` → `hospital\|box_hospital_cabinet`, `key_police` → 프랭크 책상 포함). **주인도 열쇠가 있어야 엶** (3.1 KY4) — `unlock_cond`가 있는 보관함(비밀번호 자물쇠)은 비밀번호로만 (PB2) |
| BX6 | `lock`/`unlock` 대상으로 보관함 가능. `far` 판정 = **같은 장소**여야 함 (장소는 바로 붙은 장소까지). `seal`은 보관함에 쓰지 않음. **예외 — 차(`vehicle`) 안 보관함**: 차 문이 열려 있으면 차에 바로 붙은 장소에서도 손이 닿음 (트렁크처럼 · 넣기·꺼내기·잠금 모두 · 필·NPC 같음 — 브루스가 수송차 밖에서 돈가방 칸을 씀, 2026-12-19) |
| BX7 | **열기** = 내장 인터랙션 → **교환 화면 보관함 모드** (왼쪽 필 · 오른쪽 보관함 / 보관함 아이템 선택 = 꺼내기, 필 아이템 선택 = 넣기). 돈 없음, `box_minutes`분 경과 |
| BX8 | 잠겨 있음: 열쇠 있으면 바로 열림 / 없으면 "잠김" + **[자물쇠 따기]** (필 최종 손재주 ≥ `lock_level`, `pick_minutes`분). 모자라면 회색 "손재주 부족" / `lock_level` 비면 못 땀 / **비밀번호 자물쇠**(`unlock_cond`)는 PB2 |
| BX9 | **주인이 같은 공간(RM9)에 있으면 훔치기 판정** — 꺼내기 = 주인의 경계 게이지 (ST5~ST8), 넣기 = 몰래 넣기. 주인이 없으면 자유. 나중에 트리거로 알아챌 수 있음 (`!has(box_piano_acad_lesson_shelf, poem_book)` → 마리아 소란). 주인이 없어도 **다른 목격자 판정**은 함 (5.5) |
| BX10 | NPC도 루틴에서 넣기·꺼내기 (아이템 행동에서), 열쇠가 있으면 `lock`/`unlock` (예: 프랭크가 퇴근 때 열쇠를 책상에 넣고 잠금 → 필이 훔칠 기회) |
| BX11 | 루프 초기화: 내용물 = `item_init.csv` (`holder` = 보관함), 잠금 = `lock_init`. **`persist` 보관함은 잠금만 초기화, 내용물은 남음** (PB1) |
| BX12 | 파이썬 검사: 없는 장소·`i_` 아닌 spot → 오류 / 잠겼는데 열쇠도 주인도 `lock_level`도 `unlock_cond`도 없음 → 경고 / `capacity` 초과로 넣기 → 확정 버튼 꺼짐 |

**루프를 넘는 보관함 — `persist`** ✅ (해금 메뉴 대신 **세계 안의 장치**로)

| # | 규칙 |
|---|---|
| PB1 | `persist` = TRUE인 보관함의 **내용물**은 루프가 끝난 순간 그대로 다음 루프로 넘어감. **잠금 상태**는 매 루프 `lock_init` (다시 열어야 함) |
| PB2 | **비밀번호 자물쇠** `unlock_cond` (보통 `mem.…`): 참이면 보관함 메뉴에 **[비밀번호 입력]** 버튼 → `box_minutes`분 뒤 열림 / 거짓이면 회색 "비밀번호를 모름". 따기 불가. 열쇠·`lock_level`과 함께 쓰면 오류 |
| PB3 | 비밀번호는 대화·엿듣기·쪽지 등으로 `mem`을 얻어 앎 (7.4) → 한 번 알면 모든 루프에서 열 수 있음 |
| PB4 | **처음 내용물**: `item_init.csv`에서 `holder`가 `persist` 보관함인 행은 **게임 시작 때 한 번만** → 꺼내 버리면 영영 사라짐 |
| PB5 | `capacity` 필수 (비우면 오류). 보관함을 늘리는 것이 곧 성장 |
| PB6 | `item.csv` `no_keep` = TRUE인 아이템은 넣을 수 없음 (회색 "넣을 수 없음") |
| PB7 | 소지금(`money`)은 스탯이라 보관 불가 (MO 규칙). 지갑 같은 아이템은 가능 |
| PB8 | **NPC 접근 금지**: 루틴·트리거에서 `persist` 보관함을 쓰면 오류 (NPC가 루프를 넘는 상태를 바꾸지 못함). `owner` = `phil` |
| PB9 | **복제 허용**: 보관함 속 아이템과 세상의 같은 아이템이 함께 있어도 됨 (세상은 되돌아가고 필의 것만 넘어옴) |
| PB10 | 루프 도중 꺼낸 아이템은 다시 넣지 않으면 루프가 끝날 때 사라짐. 사망(`died`·`suicide`)으로 끝나도 보관함 내용물은 남음 |
| PB11 | 세이브: `persist` 보관함 내용물 = LP5 핵심 데이터 |
| PB12 | 파이썬 검사: `persist`인데 `capacity` 비어 있음 / `unlock_cond`와 열쇠·`lock_level`이 함께 있음 / NPC가 `persist` 보관함을 씀 → 오류. `persist` 보관함 목록 → 보고서 |
| PB13 | **같은 아이템 여러 개 허용**: 같은 아이템을 여러 개 넣어도 됨 — **칸 수(`capacity`)가 곧 한도**. 예: 돈가방을 루프마다 넣어 모아도 됨 (2026-12-16 결정 — 한 루프에 쓸 곳의 합이 돈가방 1개보다 적어 쌓아도 이득 없음, 털기를 몇 루프 쉬는 정도). 금고 칸은 무엇을 남길지 고르는 자원 (PB5) / **밸런스 기준**: 한 루프에 쓸 수 있는 돈의 합 < 돈가방 1개(`cash_bag` +500) — 큰 지출을 새로 만들어 이 기준을 넘으면 쌓임을 다시 검토 |

- 예: **필의 방 금고** `box_lodg_rm1_safe` (4칸, `mem.safe_code`). 처음 내용물 = 쓸모없어 보이는 수수께끼 물건 `stopped_watch`(6시에 멈춘 회중시계) · `old_ticket`(날짜가 지워진 버스표) → 칸 2개를 차지 → 버릴지 남길지 고민. 의미와 비밀번호 단서는 plan.md 10.4
- 금고는 당분간 **필의 방 하나만**

**NPC 아이템 행동 — `action.csv` 분류 `item`** ✅
| 행동 | target | param | 하는 일 | 시간 |
|---|---|---|---|---|
| `take` | 비움 = 바닥 / 보관함 | 아이템 | 현재 장소 바닥에서 줍기 / 보관함에서 꺼내기 | `item_act_minutes` |
| `drop` | 비움 = 바닥 / 보관함 | 아이템 | 바닥에 내려놓기 (`spot` = `i_` spot, 비우면 `i_entry`) / 보관함에 넣기 | `item_act_minutes` |
| `give` | 인물 (NPC·필) | 아이템 | 같은 장소의 상대에게 건넴 | `item_act_minutes` |
| `equip` / `unequip` | 비움 | 아이템 | 장착 (같은 슬롯 장비는 소지품으로) / 해제 | `item_act_minutes` |
| `use` | 비움 | 아이템 | `use_effect`를 자신에게, 1개 소모 | `use_minutes` |

| # | 규칙 |
|---|---|
| IA1 | `param` 종류 `item`, `target` 종류 `container`, 고유 시간 `item_act`(= `item_act_minutes`) / `item_use`(= 아이템의 `use_minutes`) 추가 |
| IA2 | 실패 코드: `no_item`(없음) · `full`(보관함 가득) · `locked`(보관함 잠김) · `far`(보관함이 같은 장소에 없음) · `absent`(`give` 대상 없음) |
| IA3 | **나비효과**: 필이 먼저 가져간 아이템을 NPC가 `take` → `no_item` → `fail` 분기 (예: 브루스가 벤치의 방망이를 못 찾고 맨손으로 술집에) |
| IA4 | 잠긴 보관함은 저절로 안 열림 → 앞 노드에 `unlock`을 명시 (루틴에서 추적 가능) |
| IA5 | `give`는 받는 쪽 동의 없이 이동 (공동 행동 아님), 받는 쪽은 앎 (몰래 넣기와 다름). 필이 가득 차 있으면 필의 발밑에 떨어짐 |
| IA6 | NPC `use`의 `mem` 효과 → 오류 (4.18) |
| IA7 | 받음·주움 전용 사건은 두지 않음 → 트리거는 `has()`의 거짓→참으로 충분 |
| IA8 | 조건식 `equipped(a, 아이템)` 추가 (4.5) |
| IA9 | `take`·`drop`·`give`·`equip`·`unequip` = `item_act_minutes`분 (장소 안 이동은 이 안에 흡수, SP5). `lock`·`unlock`은 0분 그대로 → "열기 → 넣기 → 잠그기" = 1분 |
| IA10 | **아이템은 행동이 끝나는 순간 이동** (그 전까지는 원래 자리) |
| IA11 | **필이 먼저 하면 필이 이김** — 그 사이 필이 줍거나 훔치면 NPC 행동은 끝나는 순간 `no_item`. 필 입력은 그 분 안에 반영, NPC 완료는 그 분 끝 → 결정성 유지 |
| IA12 | 3D: 시간 안에 spot까지 못 가면 걸음을 빠르게 하거나 위치 보정 (4.4 따라잡기) |

```
label | action | target                  | param        | fail
      | unlock | box_police_station_desk |              |
      | drop   | box_police_station_desk | key_police   | full      ← 퇴근할 때 열쇠를 책상에
      | lock   | box_police_station_desk |              |
      | take   |                         | baseball_bat | no_bat    ← 필이 먼저 가져가면 no_bat
      | equip  |                         | baseball_bat |
```

**필의 아이템 조작** ✅
| # | 조작 | 방식 |
|---|---|---|
| PI1 | 줍기 | 바닥 아이템 근처 `[E] 줍기` (대표 순위 `prio_pickup`, 0분). 여럿이면 바라보는 방향의 가장 가까운 것. **NPC가 루틴 `drop`으로 잠깐 내려놓은 것**(주인이 남음)을 주우면 **훔치기** — 경계 게이지 없이 목격자 판정만(5.5 · 주인도 목격자, 주인이 보면 ST8 들킴) · `steal_minutes`분 · `acted(steal, 주인)` (돈가방 털기 plan 8.3 · 2026-12-19) |
| PI2 | 소지품 화면 | 단축키, 열려 있는 동안 시간 정지 (TS3), 전투 중 금지. 아이템마다 [장착/해제] [사용] [버리기]. [사용]은 `use_effect` + 그 아이템을 `item` 칸에 쓴 `player_action` 행(조건이 맞을 때만)을 함께 보여 줌 (6.1 SD4) |
| PI3 | 사용 | 화면을 닫으면 `use_minutes`분 경과 + `use_anim`. 0분 아이템은 즉시 |
| PI4 | 버리기 | 필의 발밑 실제 위치 (SP8-4) |
| PI5 | **보이게 선물하기** | 거래 모드 이동 목록에서 아이템마다 **[선물]** 표시 → 돈 없이 이동 + `gifted(아이템, 대상)` → 트리거로 반응 (호감 등). `no_sell` 아이템은 선물도 불가 → 몰래 넣기만 (TD3) |

**필의 소지 한도 — 칸 수** ✅
- `phil_slots`칸 (config). 아이템마다 `stack`까지 한 칸에 겹침. **장착한 아이템은 칸을 차지하지 않음**
- 한도 초과: 교환·보관함 화면은 확정 버튼 꺼짐 / 줍기는 "가방이 가득 참" 안내 후 줍지 않음 / NPC `give`는 발밑에 (IA5)
- NPC는 소지 한도 없음

**교환 화면 (거래·훔치기 공통)**
```
┌─ 필의 소지품 ─┐  ┌── 이동 상황 ──┐  ┌─ NPC의 소지품 ─┐
│ 아이템 목록   │  │ → 파는 것     │  │ 개인 소지품    │
│               │  │ ← 사는 것     │  │ ── 상점 ──     │
│ 소지금        │  │ 합계 / 게이지 │  │ [상점] 아이템  │
│               │  │ [확정] [취소] │  │ 소지금         │
└───────────────┘  └───────────────┘  └────────────────┘
```
| # | 규칙 |
|---|---|
| XC1 | 내장 인터랙션 `trade`(거래) / `steal`(훔치기) — `player_action`에 행 없음. 대표 순위 `prio_talk` > `prio_trade` > `prio_steal` |
| XC2 | 화면을 열면 시간 정지 → 확정 = 이동 처리 후 시간 다시 흐름 / 취소 = 아무 일 없음 |
| XC3 | 왼쪽 필 · 오른쪽 NPC · 가운데 이동 목록. 여러 개 담기·맞교환 가능 |
| XC4 | NPC 장착품은 회색이지만 고를 수 있음 → 사는 가격 × `equip_price_pct`%, 경계 상승 × `equip_alert_pct`%. 빼앗기면 슬롯이 비고 3D 반영 (EQ4) |
| XC5 | 대상 NPC가 그 장소 상점의 `seller`이고 SH4·SH5를 만족 → `[상점]` 아이템이 NPC 창 아래에 따로 묶여 보임 (상점이 여럿이면 상점별로 묶음) |
| XC6 | 확정 후 `trade_minutes` / `steal_minutes`분 경과, 대상 노드는 `player_talk` 규칙. 대상이 `block`이면 열 수 없음 |
| XC7 | 회색 구분: "장착 중" = 회색 + 장착 테두리 (고를 수 있음, 어려움) / "불가" = 어둡게 + 자물쇠 (고를 수 없음) |
| XC8 | 필의 장착품은 이동 목록에 담는 순간 자동으로 장착 해제 |

**거래 모드**
| # | 규칙 |
|---|---|
| TD1 | 필의 아이템 선택 = 팔기 / NPC의 아이템 선택 = 사기 |
| TD2 | 사는 가격 = 기준 가격 (상점이면 `shop_item.csv` 가격) / 파는 가격 = 기준 가격 × `sell_pct`% (버림) |
| TD3 | `no_sell` = TRUE → 필 쪽에서 "불가". NPC에게 넘기려면 몰래 넣기뿐. NPC가 가졌으면 필이 사기는 가능 (`price`가 있을 때) |
| TD4 | 내는 쪽 `money`가 모자라면 확정 불가. NPC도 돈이 있어야 삼 |
| TD5 | 상점은 돈 무한, 판매자 `money` 변화 없음 (개인 소지품 거래만 판매자 돈이 바뀜). 상점이 사들이는 아이템 = 그 상점이 파는 아이템뿐. 재고는 매 루프 초기화 |
| TD6 | `rel(target, phil, trust) < cfg.trade_trust_min` → 거절 bark, 화면 안 열림 (트리거로 덮어쓰기 가능) |
| TD7 | 거래 후 `acted(trade, 대상)` / 영업 외 협상 실패 `acted(trade_closed, 대상)` (SH14) |

| | 필이 사기 | 필이 팔기 | 훔치기 / 몰래 넣기 |
|---|---|---|---|
| `price` 빈칸 | ❌ | ❌ | ✅ |
| `no_sell` = TRUE | ✅ (`price`가 있으면) | ❌ | ✅ |

**훔치기 모드 — 경계 게이지**
| # | 규칙 |
|---|---|
| ST1 | NPC의 아이템 선택 = 훔치기 / 필의 아이템 선택 = 몰래 넣기 |
| ST2 | 필의 소매치기 능력 = `(최종 손재주 + 최종 은신) ÷ 2` (새 스탯 없음) |
| ST3 | NPC의 경계 = `alert` 스탯 (`mind`, 0~100, 기본값 `npc_stat.csv`) |
| ST4 | 아이템별 `alert_cost` (훔치기·몰래 넣기 모두). NPC 장착품은 × `equip_alert_pct`% |
| ST5 | 예상 경계 = 현재 경계 + 담은 아이템 `alert_cost` 합 → 가운데 게이지에 현재 경계 · 예상 경계 · 필의 능력선 |
| ST6 | 예상 경계 ≤ 필의 능력 → 들키지 않고 성공. 경계는 예상 경계로 오르고 **루프가 끝날 때까지 내려가지 않음** → 같은 NPC에게서 계속 훔치기에 한계 |
| ST7 | 능력을 넘어도 실행 가능 (게이지 빨간색 + 경고). 확정하면 **아이템은 이동하고 즉시 들킴** |
| ST8 | 들킴 내장 반응: `rel(target, phil, trust) +cfg.caught_trust / target.anger +cfg.caught_anger / target.alert = cfg.caught_alert` + `{target}_caught` bark + `acted(steal_caught, 대상)` → 그다음은 트리거 (경찰 부르기, 호전성에 따라 되찾으러 싸움 등) |
| ST9 | 몰래 넣은 아이템은 NPC가 모르는 채 소지품에 들어감 → 트리거가 `has(ned, poem_book)` 등으로 반응 |
| ST10 | `stat_mod.csv` `drunk_mod`가 `alert`를 낮춤 → 취한 사람은 훔치기 쉬움 |
| ST11 | **다른 목격자 판정** → 5.5 (WT). 교환 화면 게이지 옆에 목격자 아이콘 |

- 밸런스 감각: 게임 초반 필 능력 (30 + 30) ÷ 2 = 30 → 거의 불가능 / 상한 60까지 키우고 장갑 +10 → (70 + 60) ÷ 2 = 65 → 가능 (상한은 4.17 GR3)

### 5.5 목격자 판정 ✅
피해자 판정(ST 경계 게이지)과 별도로, **그 자리에 있던 다른 사람이 봤는가**. 원칙: 주사위 없는 **문턱** · **미리 보여 줌** · **장소 단위** (SP1)

**어떤 행동에 — `player_action`의 `witness`**

| 값 | 의미 | 예 |
|---|---|---|
| `none` (비움) | 목격과 관계없음 | 운동 · 잠 · 칭찬 · 라디오 끄기 |
| `stealth` | **은신 판정** — 안 들킬 수 있음 | 자물쇠 따기 · (내장) 훔치기·몰래 넣기·보관함 꺼내기·넣기 |
| `always` | 같은 장소의 모두가 봄 (판정 없음) | 주먹 · 밀치기 |

| # | 규칙 |
|---|---|
| WT1 | **목격자 후보**: 필과 **같은 공간**(RM9) · `.shown` · 자는 중 아님. **피해자 제외** (ST 게이지가 맡음). `object`·`animal` 제외 |
| WT2 | **필의 능력 = 최종 `stealth`(은신)** (피해자 판정의 소매치기 능력 ST2와 분리 → 은신이 따로 의미를 가짐) |
| WT3 | **목격 수치** = 목격자 최종 `perception` + 담은 아이템 `alert_cost` 합 × `witness_cost_pct`% (큰 물건일수록 눈에 띔). 자물쇠 따기는 아이템 대신 `pick_witness_cost` |
| WT4 | **산만함**: 대화 중인 목격자는 관찰력 −`witness_talk_pen`. 취하면 `stat_mod` `drunk_mod`가 관찰력을 낮춤 |
| WT5 | 목격 수치 > 필의 은신 → 그 목격자는 **봄**. 목격자마다 따로, 확정한 분의 시작 상태로 판정 (TR13) |
| WT6 | **미리 보여 줌**: 교환 화면 게이지 옆(자물쇠 따기는 버튼 옆)에 목격자 얼굴 아이콘 🟢 못 봄 / 🔴 봄. 빨강이 있어도 실행 가능 (ST7과 같음) |
| WT7 | **본 결과**: 행동 자체는 성공 (아이템 이동·문 열림). 목격자 내장 `call` 반응 **`saw_crime`** → `rel(self, phil, trust) +cfg.saw_trust` (`self` = 목격자) + bark `{witness}_saw`. 그다음(신고·피해자에게 알리기·체포)은 트리거로 덮어씀 |
| WT8 | **`saw(a, 행동[, 대상])`** = 오늘 a가 필의 그 행동을 봤는가 (루프마다 초기화). `always` 행동은 같은 공간(RM9)의 모두에게 기록 → **전투 목격 트리거(CB9)도 이 함수로 통일**. 내장 훔치기 행동 이름 = `steal` · `slip`(몰래 넣기) · `box_take` · `box_put` · `eavesdrop`(엿듣다 들킴, 7.2 OH8) |
| WT9 | **자는 피해자**: 경계 × `asleep_alert_pct`% → 훔치기 쉬움. 들키면 깨어나 ST8 반응 |
| WT10 | **시끄러운 행동**(`always`)은 같은 공간(RM9)에서 자는 NPC를 깨움 → 내장 반응 `woken` |
| WT11 | **자는 NPC 깨우기** `wake_npc` (`interact`, `asleep(target)`): 내장 반응 `woken` → `target.anger +cfg.woken_anger` + bark `{target}_woken` → `call`이라 끝나면 남은 `sleep`으로 복귀 (TR9). 트리거로 덮어쓰기 가능 (깨우면 대화가 열리는 등) |
| WT12 | 파이썬 보고서: 행동별 목격 처리 방식 · `saw()`를 쓰는 트리거 목록 |

```
식당 — 루시(관찰력 50) · 클레어(관찰력 40, 네드와 대화 중 −30 → 10)
필 은신 45, 피해자 네드에게서 지갑(alert_cost 20) 훔치기
  루시   50 + 20×50% = 60 > 45 → 봄 🔴
  클레어 10 + 10     = 20 ≤ 45 → 못 봄 🟢
→ 루시가 나간 뒤 훔치면 성공 / 아니면 루시 saw_crime → 루시 트리거가 프랭크에게 알리러 감
```

- 상수: `witness_cost_pct` · `witness_talk_pen` · `pick_witness_cost` · `saw_trust` · `asleep_alert_pct` · `woken_anger`

---

## 6. 루프 시스템

### 6.1 루프의 끝·잠·침대·스스로 죽음 ✅
남는 것은 6.2 · 루프를 넘는 보관함은 5.4 PB · 시작 연출은 6.3

**루프가 끝나는 조건 (LE)**

| # | 규칙 |
|---|---|
| LE1 | 루프는 06:00에 시작해 **`day_end`(`30:00` = 다음 날 06:00)에 반드시 끝남**. 예외는 사망과 책갈피 불러오기(`rewound`, 6.4)뿐. 잠으로 하루를 끝내는 버튼은 없음 |
| LE2 | **마감**: `day_end`가 되면 필이 무엇을 하고 있든 **갑자기 끊는 연출** (화면이 끊기고 라디오 음악 → 숙소 침대에서 06:00, 원작 연출) |
| LE3 | **사망**: `player_action`의 `ends_loop`가 `died`(사고 `situation`, 예: `fall_death`) 또는 `suicide`(스스로 고른 `interact`, 아래 SD)인 행. 그 자리에서 끝남 → 사망 연출 후 바로 06:00, 남은 시간은 진행하지 않음 |
| LE4 | **기절은 사망이 아님**: 건강 0(`punched`) 등은 기절 후 깨어남, 루프 계속 |
| LE5 | **결정성**: 판정은 분 경계에서만. 같은 분에 겹치면 사망(`suicide`·`died`) 우선 |
| LE6 | 순서: 끝 판정 → NPC 로직 정지 → 연출 → `end.` 값 확정 → **엔딩 판정 (6.5)** → `phil_wake` 적용 (4.17) → 초기화 → 06:00 |

| `end.reason` | 조건 |
|---|---|
| `died` | LE3 사고·싸움 등 (`situation`) |
| `suicide` | LE3 스스로 고른 죽음 (`interact`, SD) |
| `slept` | `day_end`에 자는 중 (`.sleeping`) |
| `passed_out` | `day_end`에 기절·`situation` 중 (취해 쓰러진 채 아침 등) |
| `stayed_up` | `day_end`에 깨어 있음 |
| `rewound` | 책갈피를 불러와 그 루프를 포기 (6.4 BM1) — `day_end`를 기다리지 않고 그 자리에서 끝남 |

- 그 밖의 `end.` 값: `end.time`(사망이 아니면 `day_end`) · `end.sleep`(잔 시간 합계, 분) · `end.스탯` → 4.17
- 게임 엔딩(루프 탈출)은 `end.reason`과 별개 → 6.5 (`day_end`에 끝난 날만 판정)

**침대 (BD)**

| # | 규칙 |
|---|---|
| BD1 | 침대 = 캐릭터 spot, **`bed_` 접두어** (4.14 SP9). **한 spot에 한 명**. 2인용 = spot 두 개 (`bed_1`·`bed_2`), 소파 등도 `bed_sofa`처럼 |
| BD2 | **NPC는 침대를 직접 고름**: `sleep` 노드의 `spot` 칸에 필수. 장소 = 노드를 실행할 때 NPC가 있는 곳 → 다른 집에서 자려면 앞에 `move` |
| BD3 | **기본 침대**: `character.csv`의 `bed` (자기 `home`의 `bed_` spot) → 묶음에서 `{self.bed}`. 다른 곳에서 잘 때는 노드에 직접 적음 |
| BD4 | **부부·가족**: 같은 방, 각자 다른 spot (예: 남편 `bed_1`, 아내 `bed_2`) |
| BD5 | **다른 NPC가 이미 자고 있음** → 실패 코드 `occupied` → `fail` 분기. 비우면 그 장소 `entry` 근처에서 잠 (침대 없는 잠). 필이 누워 있으면 SL7 |
| BD6 | 파이썬 검사: `sleep` 노드의 `spot`이 비었거나 `bed_`가 아님 → 오류 / `{self.bed}`를 썼는데 `bed`가 비어 있음 → 오류 / 같은 `home`·같은 `bed`를 쓰는 사람이 둘 → 경고 |

```
마리아 시트 (다른 집에서 자는 예)
label | cond                    | action | target   | spot     | _note
      | chose(tk016_late, stay) | move   | lodg_rm4 |          | 리타 방에서 묵음 (가상 예)
      |                         | sleep  |          | bed_sofa | 다른 NPC가 있으면 occupied → entry 근처
      |                         | end    |          |          |
```

**잠 (SL)** — 필·NPC 공통 `sleep` 행동. 기절과 같은 엔진(조작을 빼앗음)이지만 **스스로 시작하고 깰 시각을 미리 고름** · 시간은 한 번에 경과

| # | 규칙 |
|---|---|
| SL1 | `action.csv` **`sleep`** (stay 계열): 상태 `.sleeping`, 기본 동작 `sleep`, 시간 = `duration`/`end`, **비우면 `day_end`까지**. 자는 NPC에게는 말 걸기 불가 (`player_talk` = `block`) |
| SL2 | **필**: 어디서나 `sleep` 상호작용 (`player_action`, 전투·대화 중 제외). 근처(`interact_range`)에 빈 `bed_` spot이 있으면 그 침대에, 없으면 그 자리에서. NPC가 자는 침대는 회색 "누가 자고 있음" |
| SL3 | **시간 선택 창**: `sleep_step_minutes` 단위, 최대 `sleep_max_minutes`. 깰 시각을 미리 보여 줌 (예: 20:00에 10시간 → 06:00 = 그대로 마감). **`day_end`를 넘는 칸은 마지막 한 칸 "06:00 = 그대로 마감"으로 묶어 보여 줌** (예: 18:28에 깨면 … 05:58 · 06:00 마감 — 단계 4 잠 튜토리얼). 창이 떠 있는 동안 시간 정지 · [취소] 있음. **가장 긴 칸 하나만**: 레일 집중 모드의 잠 (FO6) · 레일 `sleep` = `auto` (RL6) |
| SL4 | 진행: **고른 시각까지 한 번에 경과** (TS3) — NPC 로직은 1분씩 평소대로 돌고 화면만 넘어감. 도중에 필을 깨우는 일(SL7·SL8)이나 대화·컷신이 생기면 그 분에 멈춤 |
| SL5 | **[일어나기] 버튼 없음** — 깰 시각은 SL3 창에서 미리 고름 (기절과의 차이 = 스스로 시작·시간 선택). 일찍 깨는 것은 SL7·SL8만 |
| SL6 | **회복**: 1시간마다 `fatigue −sleep_fatigue_per_h`, `drunk −sleep_drunk_per_h`. 침대가 아니면 × `sleep_rough_pct` |
| SL7 | **침대 주인이 옴**: NPC의 `sleep`이 **필이 누운 침대**를 지정하면 내장 `call` 반응 **`found_sleeper`** → 필을 깨움 + bark `bk{nnn}_sleeper` + 그 NPC의 `self.anger +cfg.sleeper_anger / self.alert +cfg.sleeper_alert` → NPC는 그 침대에서 잠. 트리거로 덮어쓰기 가능 (CB1과 같은 방식) / 필은 그 자리에서 일어선 상태 |
| SL8 | 그 밖에 깨는 경우: 고른 시간이 다 됨 / 공격받음 (깬 뒤 `woken_stun_minutes`분은 방어 불가) / 트리거가 `sleep` 노드를 끊음 (`jump`·`call`, 4.12) |
| SL9 | 조건식 `.sleeping` · `asleep(a)` (4.5) → 자는 NPC에게서 훔치기 같은 기회. 자는 피해자·깨우기는 5.5 WT9~WT11 |
| SL10 | 자는 중에 `day_end` → `slept`로 끝남 (깨우지 않음) |

- 상수 (`config.csv`): `day_end` · `sleep_max_minutes` · `sleep_step_minutes` · `woken_stun_minutes` · `sleep_fatigue_per_h` · `sleep_drunk_per_h` · `sleep_rough_pct` · `sleeper_anger` · `sleeper_alert`
- 파일: `action.csv`(`sleep`) · `player_action.csv`(`sleep`, `fall_death`, `shoot_self`, `jump_cliff`, `jump_tower`, `toaster_bath`, `overdose`, `ends_loop`·`item` 컬럼) · `item.csv`·`item_init.csv`(`pistol`, `toaster`) · `character.csv`(`bed`) · `tpl.csv`(`go_home`)

**스스로 죽음 (SD)** — "오늘 포기" 메뉴 대신. 원작에 가깝고, 방법을 **플레이어가 찾아내는** 재미

| # | 규칙 |
|---|---|
| SD1 | `player_action`의 **`interact`** 행에 `ends_loop` = **`suicide`** → `end.reason` = `suicide` (사고·싸움 사망 `died`와 따로 기록). 파이썬 검사: `interact` + `died`, `situation` + `suicide` → 오류 |
| SD2 | **실수 방지**: 대표 행동(짧게 누르기)이 될 수 없음 → **원형 메뉴에서만**. 고르면 확인 창 한 번 |
| SD3 | `locked`는 항상 비움 (조건이 맞을 때만 보임, 값이 있으면 파이썬 오류). 방법은 아이템·장소·상태 등으로 숨겨 둠 |
| SD4 | **아이템으로 하는 방법**: `player_action`의 `item` 컬럼 = 그 아이템을 가졌을 때만 가능 + 소지품 화면 [사용] 아래에도 나옴 (PI2). 아이템 `use_effect`로 처리하지 않음 (일반 사용과 분리, 확인 창 적용) |
| SD5 | **연출 수위**: 행동 직전에 화면을 끊고 소리만 → 06:00 연출 (직접 묘사 없음) |
| SD6 | 그 자리에서 끝남 (LE3). `phil_wake`·`ends()`에서 `suicide`를 따로 쓸 수 있음 |
| SD7 | 행동 행의 `journal` → 끝난 루프의 일지 탭 마지막 줄 |

| id | 이름 | 조건 | `item` | 비고 |
|---|---|---|---|---|
| `shoot_self` | 권총 | | `pistol` | 경찰서 책상 보관함(`box_police_station_desk`)의 권총을 훔쳐야 함 |
| `jump_cliff` | 절벽에서 뛰어내리기 | `phil.place == cliff` | | 절벽까지 가야 보임 |
| `overdose` | 약을 한꺼번에 삼키기 | `has(phil, medicine, 3)` | `medicine` | 약 3개를 모아야 보임 |
| `jump_tower` | 종탑에서 뛰어내리기 | `phil.place == church_tower` | | 종탑은 잠김 → 교회 열쇠(`key_church`)를 훔쳐야 함 |
| `toaster_bath` | 욕조에 토스터 던지기 | `phil.place == lodg_bath` | `toaster` | 원작 장면. 토스터는 숙소 식당 (차에 뛰어들기 대신 — 차는 움직이지 않음 VH) |
| `jump_cliff_marmot` | 마못을 안고 절벽에서 뛰어내리기 | `phil.place == cliff && marmot_held` | | 마못을 훔쳐 안고 절벽까지 가야 보임 (plan.md 8.2 `marmot_steal`) |

- `pistol` (`item.csv`): 슬롯 없음(장착·전투에 안 씀), `no_sell`, 처음 위치 `box_police_station_desk`

### 6.2 루프를 넘어 남는 것 ✅

| 구분 | 대상 | 다음 루프 | 근거 |
|---|---|---|---|
| **필의 기억** | `mem` 변수 · 일지 | **남음** | 4.18 · JN7 |
| **필의 몸** | 스탯 기본값 | **남음** + `phil_wake` 조정 | RS1 |
| | `health`·`drunk`·`fatigue`·`money`·`alert` | 초기화 | 4.17 |
| | 소지품·장착품 | 초기화 (빈손 · 자기 방 열쇠만, IN6) | IN2 |
| | 위치 | 06:00 `lodg_rm1`의 `bed_` | LE2 |
| **루프를 넘는 보관함** | `persist` 보관함 내용물 (필의 방 금고) | **남음** (잠금은 초기화) | PB1 |
| **NPC** | 스탯·관계(NPC → 필 포함)·루틴·노드·실패 정보·상태값·소지품 | 초기화 (루틴 처음부터, `item_init.csv`대로) | RS1 · IN2 |
| **세상** | 그날 변수 · 문 · 보관함 · 바닥 아이템(SP8-4 위치 포함) · 트리거 소모 · 이벤트 진행 | 초기화 | 4.18 · 3.1 · BX11 · IN2 |
| **오늘 기록** | `met`·`talked`·`chose`·`acted`·`gifted` | 초기화 | 4.5 |
| **지난 루프 기록** | `ever_talked`·`ever_chose`·`ends()` | **남음** | LP3 · LP4 |
| **내장 값** | `loop` | +1 | LP1 |

| # | 규칙 |
|---|---|
| LP1 | `loop`는 **첫 루프가 1**, 06:00 새 루프 시작 때 +1. 사망으로 끝난 루프도 한 번으로 셈 |
| LP2 | 루프 도중 얻은 `mem`·스탯 성장은 **끝난 방식과 관계없이 남음** (죽어도 남음). 대가는 `phil_wake`로만 |
| LP3 | **지난 루프 기록** `ever_talked(대화 id)` · `ever_chose(대화 id, 선택지)` → ① UI: 읽은 대사 빨리 넘기기, 선택지에 "고른 적 있음" 표시 ② 조건식 ("처음 들을 때만 놀람" 등). 남는 것은 **기록뿐**, 세상은 그대로 → `mem`과 역할이 겹치지 않음 |
| LP4 | **끝난 방식 횟수** `ends(reason)` → 루프 시작 연출(6.3), **필의 반응·연출** 변화 |
| LP5 | `mem` · 일지 · 필 스탯 기본값 · LP3·LP4 기록 · 지난 루프 `end.` · `persist` 보관함 = **세이브의 핵심** (6.4 ① 층) |
| LP6 | NPC 루틴·트리거에서 `ever_…`·`ends()`·`end.` 사용은 허용하되 **꼭 필요할 때만** ("세상은 매번 같음" 원칙, 6.3). **보고서에 따로 모아** 루프 사이 의존을 추적 |

### 6.3 루프 시작 연출 ✅
**원칙: 세상은 매번 똑같고, 달라지는 것은 필의 반응뿐** (같은 라디오·같은 아침 속에서 필만 변하는 대비)

**순서**

| # | 규칙 |
|---|---|
| WK0 | **오프닝** (새 프로필에서 한 번만): 오프닝 컷신(WK15) → 끝 연출 없이 WK1의 시계 장면 `05:59` → `06:00` → 루프 1. 오프닝은 루프 밖 — 시계 정지·NPC 로직 없음·`loop`를 세지 않음. 엔딩 뒤 [이어서 놀기] (ED6)에는 나오지 않음. 내용은 plan.md 6장 |
| WK1 | **끝 연출**(`end.reason`별) → 암전 → 시계 `05:59` → `06:00` 장면 → 필이 침대(`lodg_rm1`의 `bed_`)에서 깨어남 → **필의 반응**(가변) → 조작 시작 |
| WK2 | 끝 연출: `stayed_up` = 갑자기 끊김 (LE2) / `slept` = 조용히 암전 / `passed_out` = 흐려지며 암전 / `died`·`suicide` = 화면이 끊기고 소리만 (SD5) / `rewound` = 되감기 효과 (6.4 BM6) |
| WK3 | 시계 장면까지는 로직 시간 밖 (시계 정지). **깨어나는 순간 = 06:00**, NPC 로직도 이때 시작 |
| WK4 | **라디오는 세상의 일부이고 고정**: `radio`(`npc_002`) 루틴이 06:00에 방송 시작 (음악 → DJ 멘트, 매 루프 똑같음). 필이 방을 나가도 방송은 계속. `loop`·`ends()`로 방송을 바꾸지 않음. **예외**: 엔딩 아침(루프 밖, ED5)은 엔딩 전용 방송 |
| WK5 | 음악은 **오리지널 곡** (원작 곡 사용 안 함) |

**필의 반응 — `dlg_001`의 `mo001_wake`**

| # | 규칙 |
|---|---|
| WK6 | `ctl`의 `?` 조건 묶음 → 위에서부터 처음 참인 것 하나 (7.7, 새 테이블 없음). 깨어나는 동작 = `anim` 칸 |
| WK7 | 조건: `loop` · `ends()` · `mem.…` · `ever_…` · 지난 루프의 `end.…` (4.17) |
| WK8 | **단계 1**(`mem.rail_stage == 1`): 평범한 아침 (기시감 없음). 조작 안내를 여기에 붙임. 초반 줄은 `loop`가 아니라 단계로 고름 (6.6 RL3) — 단계 1을 다시 해도 같은 줄 |
| WK9 | 첫 루프의 `end.reason` = `none` → `end.reason`·`end.스탯`을 쓰는 줄은 단계 1 줄보다 아래에. `end.ending`(엔딩 뒤 첫 아침)은 첫 루프·레일 단계에 빈 값이라 맨 위에 둬도 됨 |

```
ctl | cond                                         | speaker | text                         | anim
?   | mem.rail_stage == 1                          | phil    | 또 이 동네군. 하루만 버티자.  | wake_normal
?   | end.reason == suicide && ends(suicide) >= cfg.suicide_streak_min | phil    | ……역시 안 되는구나.          | wake_still
?   | end.reason == suicide || end.reason == died  | phil    | (숨을 몰아쉰다) 살아 있어……? | wake_gasp
?   | mem.rail_stage == 2                          | phil    | 잠깐, 이 노래…… 어제도?      | wake_confused
?   | end.reason == rewound                        | phil    | ……다시, 그 순간으로.          | wake_still
?   | end.drunk >= cfg.drunk_heavy_min             | phil    | 머리가…… 안 아프네?          | wake_normal
?   |                                              |         |                              | wake_normal
```
- 마지막 빈 `?` = 그 외 (혼잣말 없이 일어남) → 반복될수록 말수가 줄어듦
- 파일: `csv_edited/dlg_001.csv`

**편의·표시**

| # | 규칙 |
|---|---|
| WK10 | **건너뛰기**: `loop >= cfg.wake_skip_from`부터 버튼으로 끝 연출·시계 장면을 건너뜀. 필의 반응 한 줄은 남음 |
| WK11 | **짧은 버전**: `loop >= cfg.wake_short_from`부터 시계 장면을 자동으로 줄임 |
| WK12 | **루프 횟수는 화면에 띄우지 않음** (몰입). 일지 탭 제목에만 "N번째 아침" |

**라디오 끄기 — `radio_off`**

| # | 규칙 |
|---|---|
| WK13 | `player_action` `radio_off` (`interact`, 대상 `radio`): 효과 `radio_silenced = TRUE` (그날 변수) → 라디오 트리거(`npc_002_trg` `off`)가 `radio_silenced && !radio_broken`이면 처리 구간 `on_off` — 조용히 꺼짐 (`end`). **그 루프에서만** 효과 (다음 아침엔 다시 똑같이 켜짐 — 원작의 반복 감각) |
| WK14 | **부수기는 끄기와 따로** → **`radio_smash`**(`loop >= 10`부터 보임, 꺼진 라디오도 부술 수 있음): 효과 `radio_silenced = TRUE / radio_broken = TRUE` → 트리거 `smashed`(우선순위가 `off`보다 높음)가 처리 구간 `on_smashed` — 잡음 1분(`radio_crackle`) 뒤 부서진 채 멈춤. 다음 아침엔 멀쩡함 |

**컷신 형식**

| # | 규칙 |
|---|---|
| WK15 | **컷신 = 정지 그림 + 대사창** (비주얼 노벨식): 확대·이동·파티클 효과 없음, 그림 전환은 페이드·암전만, 스탠딩 없음(인물은 그림 안에만). 소리는 씀. **전체 건너뛰기 없음**, 대사는 한 줄씩 넘김. 적용: 오프닝(WK0) · 엔딩 컷신(ED5) · 차 컷신(VH4). 그림 목록·대본은 plan.md (오프닝 6장, 엔딩 10.2) |

**컷신 시트** (`cutscene.csv` 하나)

| # | 규칙 |
|---|---|
| CS1 | **컷신 id** = `opening`(WK0) · `end_radio`(엔딩 아침 라디오, ED5) · 엔딩 컷신(`ending.csv`의 `cutscene` 칸, 예: `end_true`·`end_good`) · 차 컷신 `{차 id}_leave`·`{차 id}_return` (VH4, 예: `van_leave`). 전역 중복 금지 (1.3) |
| CS2 | **시트** = 모든 컷신을 **`cutscene.csv` 한 시트**에. 컬럼 `cut, pic, ctl, cond, speaker, text, sound, voice, _note` — `cut`(컷신 id)을 채운 줄에서 새 컷신이 시작되고, 비우면 위 컷신이 이어짐 (대사 시트의 `dlg`와 같은 방식). **컷신 경계**: 그림·`?` 묶음·`speaker`는 넘어가지 않음 → 새 컷신 첫 줄은 `speaker` 필수(서술이면 `narr`), `pic`이 비면 그림 없이 시작 / 소리는 지금 나오는 소리가 그대로 이어짐 (예: `end_radio`의 곡이 `end_good`까지) |
| CS3 | `pic` = 그림 id **`{컷신 id}_{nn}`** (예: `end_true_01`). 채워진 줄에서 그림이 바뀜(페이드), 비우면 앞 그림 그대로. 그림이 없는 컷신(`end_radio`)은 지금 게임 화면 위에서 소리·대사만 재생 |
| CS4 | 대사 분기는 7.7 `ctl`·`cond` 그대로 (예: 기억에 따라 한 줄이 바뀜). **선택지 없음** |
| CS5 | `sound` = 효과음·곡 이름 (비우면 앞 소리 계속, `stop` = 끔) / `voice` = 목소리 id — 대사 시트와 같은 규칙 (7.8) |
| CS6 | 파이썬 검사: 쓰는 곳(CS1)의 컷신 id가 `cutscene.csv`에 없음 · 없는 그림 · 컷신 첫 줄 `speaker` 빔 · `?` 묶음이 컷신 안에서 닫히지 않음 → 오류 / 컷신 목록·그림 목록 → 보고서 |
| CS7 | **서술 줄** = `speaker`에 `narr` (이름 없는 대사창, 예: "(필이 알람을 06:00에 맞춘다)"). 비우면 위와 같은 사람(DE1)이라 서술은 반드시 `narr`. `narr`는 **예약어** — `character.csv`에 없고 인물 참조(`ref:character`) 검사에서 제외 |

- 상수: `wake_skip_from` · `wake_short_from`

### 6.4 세이브·책갈피 ✅

**저장의 세 층**

| 층 | 내용 | 칸 수 |
|---|---|---|
| ① 루프를 넘는 데이터 | `loop` · `mem` · 일지 · 필 스탯 기본값 · `ever_…` 기록 · `ends()` · 지난 루프 `end.` · `persist` 보관함 (LP5) · 본 엔딩 목록 (6.5 ED5) | 프로필마다 1 |
| ② 자동 저장 | ① + 지금 루프의 재실행 기록 (일반 "이어하기") | 프로필마다 1 |
| ③ **책갈피** | 지나간 하루의 **한 순간**. 불러오면 **지금 루프를 포기하고, 새 루프에서 그 순간까지 같은 하루를 다시 살아 낸 것**이 됨 (원작적 연출 + 편의) | 프로필마다 `bookmark_slots` |

**자동 저장 (SV)**

| # | 규칙 |
|---|---|
| SV1 | **자동 저장 한 칸**: 06:00 · 게임 종료 · `save_interval_minutes`마다. 일반적인 수동 저장은 없음 → 죽음·선택을 되돌릴 수 없음 |
| SV2 | 프로필 `save_profiles`개, 각각 별도 게임 |
| SV3 | **루프 도중 상태 = 재실행 기록**: 필이 일으킨 로직 사건만 `분, 사건 종류, 대상, 값` (상호작용·대화 선택·거래·전투 **결과**·장소 이동·잠). 불러오면 06:00부터 로직만 빠르게 다시 돌림 (결정성 → 파일이 작고 빠뜨리는 상태 없음) |
| SV4 | 3D 연출 정보는 따로: 필의 위치·방향, 떨어뜨린 아이템 위치 (SP8-4) |
| SV5 | 대화·전투·`situation` 도중에는 자동 저장하지 않음 → 끝난 다음 분에 |
| SV6 | 데이터 버전(CSV 해시)이 다르면 ②를 버리고 **그 루프 06:00부터**. ①은 id 기준으로 유지 (없어진 id는 버리고 경고) |
| SV7 | 형식 `user://save_{n}.json`, `version` 필드 (형식이 바뀌어도 변환 가능) |
| SV8 | 개발용: 재실행 기록 = 버그 재현 파일 (4.18 실행 로그와 연결) |

**책갈피 (BM)**

```
책갈피에 저장 (루프 7, 14:20, 낸시와 대화 중)
  … 루프 12, 11:00에 불러옴
→ 루프 12 끝 연출(되감기) → loop = 13 → 06:00 기상 컷씬 (mo001_wake)
→ 시간이 흐르는 연출 (시계가 빠르게 돌고 그날 장면이 스쳐 감)
→ 14:20 낸시와 대화 중인 그 줄에서 조작 시작
→ 루프 13 일지 첫 줄 "기억을 따라 14:20까지 같은 하루를 보냈다", 이후 평소대로
```

| # | 규칙 |
|---|---|
| BM1 | **불러오기 = 루프가 끝나는 한 방식** `end.reason` = **`rewound`** → `phil_wake` 적용 (다른 끝과 같음, `rewound` 전용 조정은 필요할 때 추가) · `ends(rewound)` 집계 · `loop` +1 · `persist` 보관함 유지 |
| BM2 | 저장 내용 = **그 루프 시작 때의 ① 사본** + 그 순간까지의 재실행 기록 + 대화 위치 (BM9) |
| BM3 | **재현은 그때의 ① 사본으로** (지금 `mem`으로 돌리면 대화 `?` 분기 등이 달라짐) → 저장한 순간과 정확히 같은 세상 |
| BM4 | 재현 뒤 적용하는 값 — 아래 표 |
| BM5 | **복제 방지**: 책갈피 순간 필이 `persist` 보관함에서 꺼내 들고 있던 아이템은 불러올 때 소지품에서 빠짐 (보관함 쪽 = 지금 값). 출처는 재실행 기록으로 앎 |
| BM6 | **연출**: 되감기 끝 연출 → 06:00 기상 컷씬 (`mo001_wake`의 `end.reason == rewound` 줄) → **시간이 흐르는 연출** `bookmark_montage_sec`초 (그날 일지 기록에서 장면 몇 개) → 그 순간에서 조작 |
| BM7 | **일지**: 새 루프 탭 첫 줄 고정 문구 → 불러온 순간부터 기록 (JN15) |
| BM8 | 책갈피는 **루프를 넘어 유지**, 프로필에 속함. 목록 = `루프 N · 시각 · 장소 · 일지 마지막 줄`. 덮어쓰기·삭제 가능 |
| BM9 | **대화 중 저장 가능**: 대화는 시간 정지 → 로직은 "대화 시작 분"에 고정. 추가로 **대화 id · 지금 줄 · 지금까지 고른 선택지 경로**만 저장 → 불러올 때 대화 시작 분까지 재현 → 고른 경로를 화면 없이 다시 적용 (효과·`mem`도 같게) → 그 줄을 보여 줌. 엿듣는 대화는 노드 시간이라 일반 분 저장과 같음 |
| BM10 | **불러오기는 언제든** (대화·전투·`situation` 중에도 — 지금 루프를 포기하는 것이므로). 끝 연출 도중만 불가. 예외: 레일이 켜진 동안은 `only`에 `bookmark_load`가 있을 때만 (6.6 FO6) |
| BM11 | **저장 불가**: 전투 중(실시간 3D 상태 재현이 어려움) · `situation` 중 · 06:00 기상 컷씬 중 |
| BM12 | **해금**: 처음에는 메뉴가 회색(잠김). 튜토리얼 대화에서 `mem.bookmark_unlocked`를 얻으면 열림, 기능 설명은 그 대화 안에서. **단계 5 기상 때 필의 혼잣말**(`dlg_001` `mo001_wake`, "이번엔 그 순간을 붙잡아 둬야지")이 해금 → 단계 5 저장·불러오기 튜토리얼, 단계 6 다른 선택 (6.6 `rail.csv` 집중 모드, plan.md 5·7장) |
| BM13 | 데이터 버전이 다른 책갈피는 재현 불가 → "기억이 흐려짐" 표시, 삭제만 가능 |
| BM14 | 상수: `bookmark_slots` · `bookmark_montage_sec` |
| BM15 | 책갈피를 저장하면 엔진이 그날 변수 `bookmark_saved`를 켬 (단계 5 레일 `goal`, 6.6) |

**BM4 — 재현 뒤 필에게 적용하는 값** ("새 루프에서 그 순간까지 다시 살아 냈다")

| 항목 | 값 | 이유 |
|---|---|---|
| 세상 (NPC·변수·문·아이템 위치·NPC → 필 관계) | 책갈피 순간 | 같은 하루를 다시 살았으므로 |
| 필의 `health`·`drunk`·`fatigue`·`money`·`alert` · 소지품 | 책갈피 순간 (BM5 예외) | 그날 몸의 상태 |
| 필의 스탯 기본값 | **지금 값** (이번 깨어남의 `phil_wake` 후). 재현 구간의 성장(운동 +1 등)은 **다시 더하지 않음** | 중복 계산 방지 · 반복 불러오기로 성장을 쌓는 남용 방지 |
| `mem` · `ever_…` · `ends()` · `persist` 보관함 | **지금 값** | 필의 기억은 되돌아가지 않음 |

- 상수 (`config.csv`): `save_profiles` · `save_interval_minutes` · `bookmark_slots` · `bookmark_montage_sec`
- 변수: `bookmark_unlocked` (`mem`)

### 6.5 게임 엔딩 — 루프 탈출 ✅
규칙은 여기, **엔딩의 내용·조건은 plan.md 10장**

```
ending.csv
id,       cond,                                                                                          priority, cutscene, name
true_end, rita_together && near(rita, phil) && helped_today >= cfg.perfect_day && mem.barney_accepted && end.reason == slept,  100,      end_true, 완벽한 하루
good_end, helped_today >= cfg.perfect_day && mem.barney_accepted && end.reason == slept, 50,       end_good, 혼자 맞는 봄
```

| # | 규칙 |
|---|---|
| ED1 | `ending.csv` 컬럼 `id, cond, priority, cutscene, name, _note` (`cutscene` = 컷신 id, 6.3 CS1). `cond`가 참이면 그 엔딩, 여럿이 참이면 `priority`가 높은 것 (같으면 행 순서) |
| ED2 | **판정 시점 = 루프가 `day_end`에 끝날 때만** (LE6 순서). 그날을 끝까지 살아 낸 결과로 판정 → 원작처럼 "완벽한 하루를 보내고 아침을 맞는" 구조, 루프 도중 판정 없음 (결정적) |
| ED3 | `end.reason`이 `slept`·`passed_out`·`stayed_up`일 때만 판정. `died`·`suicide`·`rewound`로 끝난 날은 판정 안 함 |
| ED4 | 조건식은 기존 식 모두 사용: 그날 변수 · `mem` · `rel()` · `tie()` · `saw()` · `talked()` · `chose()` · `end.` · `ends()` · 루프 횟수 `loop` |
| ED5 | **엔딩이 나면**: 기상 연출은 평소와 같은 흐름(WK1~WK3: 끝 연출 → 시계 → 06:00 깨어남)에 **엔딩 전용 라디오 방송**(다음 날, 루프 밖 — 컷신 `end_radio`, CS1) → 라디오 다음부터 `cutscene` **컷신**(형식 WK15) → 크레디트. 컷신 동안 조작·NPC 루틴·트리거 없음. `phil_wake`·초기화는 하지 않음. 세이브 ①층에 **본 엔딩 목록** 기록 (프로필 단위) |
| ED6 | **엔딩 뒤**: [이어서 놀기] = 엔딩이 난 루프의 다음 루프 06:00으로 (그 루프가 보통 끝난 것처럼 `phil_wake`·초기화 후 `loop` +1, 다른 엔딩 찾기) / [처음부터] = 새 프로필. 이어서 놀기에서도 ①층 데이터 유지. 이어서 놀기 첫 아침에는 지난 루프의 `end.ending`으로 기상 반응을 고를 수 있음 (WK7) |
| ED7 | 나쁜 엔딩·가짜 엔딩도 같은 표에 넣을 수 있음 (지금은 없음, plan.md 10.1) |
| ED8 | 파이썬 검사: 정의 안 된 변수·식 오류 → 오류 / 어떤 엔딩도 도달할 수 없어 보이는 조건(쓰는 변수를 아무도 `set`하지 않음) → 경고 / 엔딩 목록·조건이 쓰는 변수 → 보고서 |

- 파일: `csv_edited/ending.csv`

### 6.6 이탈 방지 레일 — `rail.csv` ✅
초반(원작 1~6일째)에 필이 이야기에서 벗어나지 않게 **구간마다 갈 곳·할 수 있는 것을 정하는 표**. 초반 단계 1~6과, 자유 이후 필이 스스로 고른 약속(예: 낸시와 점심)에 같은 형식을 쓴다. 이야기 내용은 plan.md 7장

**역할 나눔 (2026-12-14 확정)** — 초반 흐름은 세 층이 함께 만든다

| 층 | 맡는 일 | 맡지 않는 일 |
|---|---|---|
| **레일** `rail.csv` | **필 쪽 제한만** — 갈 곳·**자동 이동**(`go` = `auto`)·숨기는 행동·마감·늦었을 때 필 스스로 하는 행동(`hurry`·`execute`)·집중 모드·단계 변수 올리기 · 구간을 맡은 NPC 노드를 `gate` 칸에 **적어 두기**(검사용) | NPC를 움직이거나 말하게 하기 (실행하지 않음) |
| **NPC 루틴** | 필을 움직이게 하는 NPC 행동 `command`·`escort`·`interrupt` 전부. **단계 노드**(`mem.rail_stage` 조건 = 레일 단계에서만 필을 이끎, RL12)와 **일반 강제 노드**(단계 조건 없음 = 자유에도 이야기에 필요하면 씀, RL12-5) | 레일 구간 밖으로 필을 끌고 가기 |
| **대사** `dlg_` | 단계별 문장 차이 (`?` 분기 `mem.rail_stage`). **명령 대사는 모든 단계에서 같게** — 강제 여부는 루틴 노드가 정함 | 강제 이동 |

**레일 단계 = 이동 자유 없음 (2026-12-14 확정)** — 레일 단계 1~6은 **스토리·튜토리얼 전달**이 목적이라 필의 이동 자유를 완전히 빼앗아도 된다
- 장소를 옮기는 구간(목표 = `phil.place == …`)은 **모두 `go` = `auto`** — 구간이 시작되면 레일이 필을 목적지로 바로 걸어가게 함 (RL4-1). 필이 직접 하는 것은 대화 선택(단계 4 네드 "한 방"도 대화 선택지)·튜토리얼 버튼(기다리기·잠·책갈피·`act:` 행동)·정해진 행동(난동)뿐. **실제 전투 타격은 레일에서 가르치지 않음** — 자유 이후 처음 타격 행동을 쓸 때 짧은 안내
- 그래서 **필은 늘 NPC 장면보다 먼저 도착해 기다린다** → NPC 루틴은 "필이 늦게 오는 경우"를 처리하지 않아도 됨 (기다리기 행을 넣지 않음). 장면 구간(`meet_rita` 등) 안에서는 `places` 안만 다닐 수 있음
- 예외 = NPC나 필의 행동이 이동을 맡는 곳: NPC가 데려가는 구간(`gate`의 `escort`, 예: `depart`) · 필의 상황 행동 구간(`late` = `execute`, 예: `rampage`)
- **자유 이후 레일**(RL10)은 이 원칙이 아님 — `go` = `free`, 약속을 어기면 풀릴 뿐

```
rail.csv (발췌)
rail,   start,               cancel, step, label,     from, goal,                     deadline, places,            route_to,   go,   barks, gate,          late,  late_act, wait_until, sleep, strike, only,          hint,           effect, _note
stage1, mem.rail_stage == 1, ,       1,    wake,      ,     phil.place == lodg_lobby, 06:10,    lodg_*,            lodg_lobby, auto, ,      ,              none,  ,         ,           none,  ,       ,              ,               ,       06:00 라디오 → 로비로 자동 이동
stage1, ,                    ,       8,    breakfast, ,     talked(tk003_breakfast),  08:48,    restaurant|…,      ,           ,     ,      rita:bf_force, none,  ,         ,           none,  ,       ,              ,               ,       리타 명령 "12시에 중계차 앞"
stage1, ,                    ,       10,   wait,      ,     time >= 11:40,            ,         lodg_rm1,          ,           ,     ,      ,              none,  ,         11:40,      none,  ,       wait,          mo001_tut_wait, ,       기다리기 튜토리얼
stage5, ,                    ,       6,    save,      ,     bookmark_saved,           ,         house_nancy_front, ,           ,     ,      ,              none,  ,         ,           none,  ,       bookmark_save, mo001_tut_save, ,       저장 튜토리얼
```

**켜고 끄기·진행 (RL1~RL3)**

| # | 규칙 |
|---|---|
| RL1 | **레일 = 같은 `rail` id의 행 묶음**. `start`(켜지는 조건)·`cancel`(풀리는 조건, 비우면 끝까지)은 **첫 행에만** (다른 행에 쓰면 오류). 레일이 꺼져 있으면 매분 `start`를 검사, **한 번에 하나만** 켜짐 — 여럿이 참이면 표의 위쪽. **켜진 레일이 없으면 아무 제한도 없음** (자유 상태). 06:00 새 루프에 켜져 있던 레일은 꺼지고 `start`를 다시 검사 → 끝내지 못한 레일은 그날 처음부터. **레일 단계(`start`에 `mem.rail_stage`)는 06:00에만 켜짐** (낮에 단계 값이 맞아도 켜지지 않음) · **그날 끝났거나 `cancel`로 풀린 레일은 그날 다시 켜지지 않음** (2026-12-18) |
| RL2 | **구간 진행**: `step` 순서로. 지금 구간의 `goal`이 참이고 `from` 시각이 지났으면 그 구간의 `effect`를 적용하고 다음 구간으로. `goal`을 비우면 루프가 끝날 때까지 그 구간. **마지막 구간의 `effect` = 레일이 끝날 때 할 일** (단계 번호를 자동으로 올리지 않음 → `mem.rail_stage = 2`처럼 직접) |
| RL3 | **진행 변수**: 초반 단계 = `mem.rail_stage` (1~6, 단계 6을 마치면 7) · 자유 = `mem.free_play`. 둘 다 `mem`이라 책갈피를 불러와도 지금 값이 남음 (BM4) → 단계 5에서 올려 둔 단계가 불러온 뒤 그대로 이어짐. **초반 진행은 `loop` 번호가 아니라 단계로 셈** (죽거나 못 마치면 같은 단계를 다시) |

**제한 (RL4~RL8)** — 레일이 켜진 동안 지금 구간의 칸이 허락한 만큼만

| # | 규칙 |
|---|---|
| RL4 | **장소**: `places`(`\|`로 구분, `lodg_*`처럼 끝에 `*` = 접두어) + `route_to`까지의 **최단 경로의 장소**(자동 허용)에만 갈 수 있음. `route_to`는 장소 id 또는 **인물 id**(그 인물이 지금 있는 장소). 그 밖으로 나가려 하면 `execute turn_back` (문 앞에서 돌아섬 + 필 혼잣말 `bk001_turn_back` — `player_action.csv` `bark`). `places`·`route_to`가 모두 비면 지금 장소만 |
| RL4-1 | **자동 이동 `go`**: `free`(비우면) = 필이 직접 걸어감, 마감에 `late` 처리 / **`auto`** = 구간에 들어서면 (`from`이 있으면 그 시각에) **필이 `route_to`로 바로 자동으로 걸어감** (`from` 전에는 지금 장소에 머묾 — 이동만 잠기고 기다리기 `wait_until`은 허용. 예: 단계 1·2·4 `to_breakfast` `from` 07:58 = 리타가 식당으로 출발하는 순간 같이 걸어감) — 이동·행동 조작은 잠기고 대화·bark·트리거는 그대로 (지나가는 길의 `barks`도 나옴), 화면은 평소 속도로 걸어감. `route_to`가 **인물**이고 `goal`이 `talked()`면 도착한 뒤 그 대화를 시작 (`execute approach`, 예: 단계 4 낸시). 잠긴 문을 만나면 그 앞에서 기다림. `auto` 구간의 `late` = `none`, `deadline` = **도착해야 하는 시각**(검사 기준). 집중 모드(`only`)와 함께 쓰면 **도착한 뒤** 집중 모드가 시작됨 (예: 단계 2 `pencil`) |
| RL5 | **늦음**: `deadline`까지 `goal`을 못 이루면 `late` — **필 쪽 처리만** (NPC를 부리지 않음, 2026-12-14에 `command`·`escort` 값을 뺌): `none`(아무것도 안 함) · `hurry`(`execute hurry`: 필이 `route_to`로 스스로 걸어감 — `go` = `free` 구간용, 레일 단계에선 잠 구간 29:00 안전장치 · **잠 구간(`sleep` ≠ `none`, `goal`이 잠)에서는 도착하면 바로 잠**, 2026-12-18) · `execute`(`late_act`에 적은 **필의 상황 행동** 실행, 예: `bar_rampage`). 필이 먼저 다가가 말을 거는 장면은 `late`가 아니라 `go` = `auto` + `route_to` 인물 (RL4-1, 2026-12-14에 `approach` 값을 뺌) |
| RL5-1 | **`gate`** = 이 구간을 맡은 NPC 노드 `인물:label` (여럿은 `\|`, 예: `arthur:lobby\|martha:lobby`). 레일은 실행하지 않고 **검사·기준표에만** 씀 (RL14). label은 그 인물 루틴의 노드·`tpl` 행·`on_` 처리 구간(트리거로 부름) 어느 것이든 됨. 아직 루틴이 없는 인물은 **만들 label 이름을 미리 적어 둠** (그 루틴을 짤 때 이 이름으로 만듦) |
| RL5-2 | **`gate`를 채운 구간의 `late`** = `none` 또는 `hurry`만 (`hurry` = 필을 `route_to`로 걸어가게 하는 것 · 레일 단계에선 장소 이동이 모두 `go` = `auto`라 쓸 일이 거의 없음). 대화가 목표(`talked()`)인 구간은 **`gate` · `go` = `auto` + `route_to` 인물 · 집중 모드 `only` = `talk:인물` 중 하나가 반드시 있어야 함** — 없으면 필이 가만히 있을 때 영원히 막힘 (부록 D11 오류). 필의 혼잣말(`mo`)은 목표로 쓰지 않음 — 혼잣말을 띄우는 곳이 없어 영원히 막힘 (2026-12-15 단계 4 잠 1). 상태(깨어남·도착 등)를 목표로 하고 혼잣말은 다음 구간 `hint`나 `barks`로. **`deadline`이 빈 구간(RL13 안전장치 밖)은 `goal`이 반드시 이뤄지는 길을 확인** |
| RL6 | **숨기는 행동**: 훔치기 · 자물쇠 따기 · 스스로 죽음(`ends_loop` = `suicide`) 은 레일이 켜진 동안 **숨김** (회색이 아니라 안 보임). 타격은 `strike`에 적은 대상만. 기다리기는 `wait_until`이 있을 때만 그 시각까지 (의자 `seat_` spot이 있는 곳에서, TS4 — 기다리기 구간의 장소에는 의자를 둠, 부록 D11). 잠은 `sleep` — `none`(숨김) · `auto`(시간 창에 "06:00 = 그대로 마감" 한 칸) · `window`(시간 창 SL3) |
| RL7 | **혼잣말**: `barks` = `장소:bark_id`를 `\|`로 나열. 그 구간에서 그 장소에 **처음 들어설 때** 필의 bark (7.5) |
| RL8 | **반복 피로 줄이기**: 레일 구간의 대화는 **전에 읽은 줄을 빨리 넘길 수 있음** (`ever_talked`로 판단). 같은 단계를 다시 할 때도 같음 |

**집중 모드 (FO)** — 튜토리얼처럼 **그 행동 하나만 하게** 할 때. `only`를 채운 구간

| # | 규칙 |
|---|---|
| RL9 | 레일 구간의 `only`를 채우면 그 구간은 **집중 모드** — 세부 규칙은 아래 FO |
| FO1 | **허용 목록**: `only`에 적은 것만 보이고 나머지 행동·메뉴는 모두 숨김. 값 = `wait` · `sleep` · `sleep:분`(시간 고정) · `bookmark_save` · `bookmark_load` · `talk:인물` · `strike:인물` · **`act:행동id`**(`player_action.csv`의 그 행동 버튼 하나, 예: `act:break_pencil`), `\|`로 나열 |
| FO2 | **이동 잠금**: 걷기 불가, 허용 대상 쪽으로 몸만 돌림 (싸움처럼 움직여야 하는 행동은 집중 모드에 넣지 않음) |
| FO3 | **시간 정지**: 허용 행동을 **시작할 때까지** 화면·로직 시간 모두 멈춤 (대화 중과 같음, TS3). 시작한 행동(기다리기·잠)은 평소처럼 흐름. `from` 전에는 집중 모드가 아님 — **멈춘 동안 NPC 노드도 넘어가지 않음**: 대화가 끝나 조건이 참이 된 `wait_until`도 그대로라, 말 걸기(GC4)로는 그 노드의 대화(예: 낸시 `front` = 첫인사)만 나옴 → 다음 대화는 레일이 `go` = `auto` + `route_to` 인물 + `talked()`로 직접 시작 (RL4-1, 단계 5 `wrong`·단계 6 `promise`). NPC가 집중 모드 장소에 도착하는 분과 `from`이 같으면 도착이 다음 분에 보이므로(TR13-2) `from`은 도착 다음 분으로 (단계 5·6 `hello` 06:36) |
| FO4 | **난입 보류**: NPC의 `interrupt`·`command`·`escort`(4.11 `action.csv`)는 집중 모드가 풀릴 때까지 미룸 |
| FO5 | **안내**: 허용 버튼을 강조하고 `hint`의 필 혼잣말(`dlg_001` `mo001_tut_…`)을 띄움 |
| FO6 | **예외 고정**: 잠은 **시간 창(SL3)에 가장 긴 칸 하나만** — `sleep:분`이면 그 분, `sleep`이면 최대(`sleep_max_minutes`) 또는 마감 칸. 집중 모드가 아닐 때의 책갈피 불러오기도 레일이 켜진 동안은 숨김 (BM10 예외) — 불러오기는 `only`에 `bookmark_load`가 있을 때만 |
| FO7 | **끝**: `goal`을 이루면 바로 풀리고, 미뤄 둔 난입이 순서대로 실행 |

**자유 이후 레일 (RL10)**

| # | 규칙 |
|---|---|
| RL10 | `start`에 `mem.free_play`가 든 레일은 **필이 고른 일**(대화 선택 `chose()` 등)로만 켜져야 하고, **`cancel` 필수 · 모든 구간 `late` = `none`**. 약속을 어기면 `cancel`로 풀리는 것이 결과 — 끌고 가지 않음. 어기면 파이썬 경고 (부록 D11) |

**레일과 루틴의 맞물림 (RL11)**

| # | 규칙 |
|---|---|
| RL11 | **레일은 NPC 루틴에 맞춘다** — 레일은 필의 움직임만 제한하고 NPC 루틴을 끊거나 끌고 다니지 않는다. 구간의 시각·장소는 그 시각 NPC 루틴의 위치에 맞춰 짓는다. `gate`를 채운 구간은 **그 NPC가 루틴대로 그 시각에 구간 장소**(`places`·`route_to`의 장소)에 있어야 하고, 구간 `deadline`은 그 노드의 끝·`!시각`과 같은 분을 피한다 (예: 리타 출발 `!12:30` → 연행 노드 12:25~12:27 → 마감 12:28). 맞출 수 없으면 레일 쪽 시각·장소를 고친다. **레일 단계의 이동 구간은 `go` = `auto`라 필이 먼저 도착해 기다리므로, NPC 장면 시각 ≥ 필의 자동 도착 예정 시각이면 맞물림** (NPC 루틴에 "필을 기다리는 행"을 넣지 않음). NPC 루틴을 짤 때마다 아래 "루틴 작업 순서"로 그 인물이 나오는 레일 구간을 대조한다 |

| # | 보충 |
|---|---|
| RL11-1 | **같은 분 도착 경합 금지**: `gate` 노드가 시작하는 분에 필이 자동 이동으로 막 도착하면 처리 순서에 따라 `absent`로 빗나갈 수 있음 → **`gate` 노드 시작은 필의 자동 도착 예정보다 1분 이상 뒤**로 (NPC와 필이 같이 걸어오는 곳은 NPC가 먼저 앉는 짧은 `stay`를 둠, 예: 리타 식당 08:04 도착 → 08:06 앉음 → 명령은 단계 3·4 08:06 · 단계 1·2 함께 먹은 뒤 08:40 / 저녁 18:24 같이 도착 → 18:25 말 걸기). 이벤트에 묶인 NPC는 **이벤트가 해산(`release`)하는 시각**부터 다음 노드를 셈 (예: 행사 07:50 해산 → 리타 평가 07:50) |
| RL11-2 | **잠긴 건물**: 자동 이동 목적지가 처음 잠긴 건물(`lock_init` = `locked`)이면 필은 그 앞에서 기다림 → 그 건물을 여는 NPC 루틴에 "필 도착 예정 전에 엶"을 넘긴 조건으로 적음 (plan.md 7장 "단계 노드 목록" 아래) |

**단계 노드 (RL12)** — 레일 단계에서만 필을 이끄는 NPC 노드

| # | 규칙 |
|---|---|
| RL12 | 필을 이끄는 NPC 행동(`command` 장소로 보냄 · `escort` 데려감 · `interrupt` 먼저 말을 걺, 4.11)은 **언제나 NPC 루틴에** 쓴다. 레일 단계에서만 해야 하는 것은 `cond`에 단계 조건을 붙인 **단계 노드**로 |
| RL12-1 | **단계 조건 표기**: 특정 단계 = `mem.rail_stage == 3` · `mem.rail_stage <= 2` · `mem.rail_stage == 3 \|\| mem.rail_stage == 4` / 레일 단계 전체 = `!mem.free_play`. 단계 6은 리타를 만나는 순간 `free_play`가 켜지므로(그 구간 `effect`) 그 뒤 노드는 자동으로 자유 쪽 |
| RL12-2 | **같은 대사, 다른 강제**: 단계 노드와 자유 쪽 노드는 **같은 `talk_id`** 를 쓴다. 레일 단계 = 대사 + 강제 행동 / 자유 = 필이 곁에 있으면 같은 대사만 (`interrupt`) · 없으면 NPC는 원래 일을 하며 필이 말을 걸면 같은 대사 (`talk_id`). 단계별 문장 차이는 대사 안 `?` 분기 |
| RL12-3 | **묶음 `stage_force`** (`tpl.csv`, 4.16): `command`·`escort` 단계 노드는 이 묶음 한 줄로 쓴다 → 펼치면 ① 단계 조건 참 = `{act}`(대사 `{talk}` + 강제) ② 거짓 = 필이 곁에 있고 아직 안 들었으면 같은 대사 `interrupt` ③ 묶음 다음 행 = 원래 노드(`stay` + 같은 `talk_id`, 끝 시각 그대로). 부르는 `tpl` 행의 `cond`에 단계 조건, `label`에 `gate` 이름 (TP4). 값 = `act`(`command`/`escort`) · `place` · `talk` · `end`(강제 노드의 끝) · `quit`(대사 `->fail`이 갈 label, 없으면 `_after`) |
| RL12-4 | **시간은 원래 루틴 그대로**: 단계 노드는 원래 노드의 시간 안에 넣고 **그 뒤 노드의 끝 시각을 바꾸지 않는다** → 단계에 따라 NPC의 하루가 밀리지 않음 (RL11). `command`의 `end` = 필이 출발하기를 기다리는 한계 (출발하면 바로 성공 · 안 가면 `refused` → 다음 행, FA4), `interrupt`의 `end` = 이 시각까지 못 걸면 실패 |
| RL12-5 | **일반 강제 노드**: 단계 조건 없는 `command`·`escort`·`interrupt`도 쓸 수 있다 — 자유에서도 이야기에 필요하면 (예: 리타가 먼저 평가를 꺼냄 `interrupt`, 체포·부탁 장면). 단 레일 단계 중에 실행될 수 있으면 **그 시각 레일 구간의 `places` 안으로만** 필을 이끌어야 하고, 아니면 `cond`에 `mem.free_play`를 붙인다. 집중 모드 중이면 FO4대로 미뤄짐. 같은 대사를 두 번 걸지 않게 `!talked(대화)`를 붙이는 것을 권함 |
| RL12-6 | **같은 분 강제 노드 겹침**: 여러 NPC가 같은 분에 필에게 강제 노드(`command`·`escort`·`interrupt`)를 시작하면 **시트 번호(`character.csv` `sheet_num`)가 작은 쪽이 먼저** (결정성) — 뒤쪽 노드는 앞 노드의 대화가 끝난 뒤(PT4 시간 정지) `cond`를 다시 판정해 거짓이면 `else`(비면 다음 행), 필이 이미 떠났으면 FA2 실패. **앞 노드를 필이 수락해 데려가거나 보내기 시작했으면**(`escort`·`command`) 뒤쪽은 FA3 실패로 본다 — 앞 대화를 거절(`->fail`)했을 때만 뒤쪽이 이어짐 (데려가는 사람이 둘이 되지 않게, 2026-12-15). 예: 파티 해산 22:00 루시 `after`(009)가 낸시 `night`(015)보다 먼저 (2026-12-15) |

```
npc_003 (리타, 발췌)
label,    cond,                 end,   action,    target, param,                                                         talk_id,         fail
bf_force, mem.rail_stage <= 2,  ,      tpl,       stage_force, act=command|place=lodg_rm1|talk=tk003_breakfast|end=08:50|quit=work
bf_eat,   ,                     08:50, stay,      ,       ,                                                              tk003_breakfast, work
review,   near(rita, phil) && !talked(tk003_review), 07:54, interrupt, phil, ,                                           tk003_review       ← 일반 강제 노드 (단계 1·2·4 ceremony gate이기도 함)
```
- 단계 1·2: 리타가 "12시에 중계차 앞 · 짐 싸요" 하고 `command` → 레일 `to_lodging`이 필의 갈 곳을 숙소로 묶음 / 단계 4·자유: 같은 대사만, 필은 어디든 감

**막힘 안전장치 (RL13)**

| # | 규칙 |
|---|---|
| RL13 | 구간이 `deadline` + `cfg.rail_stuck_min`분이 지나도 다음 구간으로 못 넘어가면 **막힘** — 개발판: 경고 창(레일·구간·`gate`·그 NPC의 지금 노드 표시) / 출시판: 로그를 남기고 그 구간의 `effect`를 적용한 뒤 다음 구간으로 넘어감. `deadline`이 빈 구간(기다리기·집중 모드·`goal` 빈 마지막 구간)은 해당 없음 |

**레일 점검 (RL14)** — 레일이 단계마다 문제없이 도는지 확인하는 기능

| # | 규칙 |
|---|---|
| RL14 | 레일 점검은 세 가지: ① 정적 검사 ② 봇 시험 ③ 디버그 메뉴. ①은 파이썬 변환기(부록 D11 — 구조·참조·값 모양), ②는 Godot을 화면 없이 돌리는 시험(`test_rail` — 루틴 시각·NPC 위치 대조는 실제로 돌려서 확인), ③은 게임 안 (2026-12-18) |
| RL14-1 | **① 정적 검사** (데이터만 읽음): `gate` 노드가 있는지 · 그 `cond`가 해당 단계를 포함하는지(단계 조건이 없으면 통과) · 노드 시각이 앞 구간 시작과 이 구간 `deadline` 사이인지 · 그 시각 NPC 위치가 구간 장소 안인지 · 대화 목표에 `gate`/`auto`+인물/`talk:` 중 하나가 있는지(RL5-2) · 자동 이동 도착 예정이 다음 `gate` 노드 시각·`deadline` 전인지(RL4-1) · 일반 강제 노드가 레일 밖으로 필을 이끄는지(RL12-5). 아직 루틴이 없는 인물의 `gate`는 **보고**(미작성 목록)만 |
| RL14-2 | **기준표 자동 생성**: 봇 시험(②)이 단계별로 "구간 · 시각 · 필이 갈 곳 · 마감·늦음 처리 · `gate` 노드 · 그 시각 각 NPC의 위치"를 표로 출력한다. **이 표를 문서에 손으로 옮겨 적지 않는다** (루틴이 바뀌면 어긋나므로) — 루틴 작업 때 이 출력을 본다 |
| RL14-3 | **② 봇 시험**: 화면 없이 단계 1~6을 하루씩 실제 규칙으로 돌림. 필 역할 봇 4종 — `ideal`(목표를 바로 이룸) · `idle`(아무것도 안 함, 집중 모드에선 허용 버튼만 누름) · `wander`(계속 레일 밖으로 나가려 함 → `turn_back` 확인) · `chaos`(죽음·책갈피 불러오기·NPC 없음 등을 시험 목록대로 일으킴). **합격 기준: `idle` 봇으로도 모든 단계가 끝까지 감** (= 레일과 단계 노드만으로 이야기가 진행됨) · RL13 막힘 0건 · 단계 변수가 순서대로 오름 |
| RL14-4 | **시험 목록 `rail_test.csv`** (형식만 정함 · **만들지 않음** — 지금은 봇 시험 코드 안에 목록, 2026-12-18): `test`(id) · `stage`(단계) · `bot` · `inject`(일으킬 일, 예: `kill@07:30` · `load@06:40` · `absent:ned`) · `expect`(기대 결과 식, 예: `mem.rail_stage == 2`) · `_note`. 결과 보고서 = 구간마다 들어간 시각 · 넘어간 방법(`goal` / 자동 이동 `auto` / `hurry` / `execute` / `gate` 노드 / RL13 막힘) |
| RL14-5 | **③ 디버그 메뉴** (개발판): 단계·시각을 골라 바로 이동 (`mem.rail_stage` 설정 + 그 시각의 루틴 상태로 시작), 지금 구간·`gate` 노드·막힘 타이머 표시 |

**루틴 작업 순서 — 레일 대조** (NPC 루틴을 새로 짤 때마다)
1. `rail.csv`의 `gate` 칸에서 그 인물 이름을 찾는다 → 만들어야 할 label 목록 (plan.md 7장 "단계 노드 목록"에도 있음)
2. 각 label의 구간 시각·장소(`places`·`route_to`)에 그 인물이 **루틴대로** 있게 짠다 (RL11). 필은 앞 구간의 자동 이동(`go` = `auto`)으로 **먼저 와 있다고 보고** 그 인물의 장면 시각을 정한다 — 필을 기다리는 행은 넣지 않음. 단 **필 도착과 같은 분에 시작하지 않게** (RL11-1), 이벤트에 묶였으면 해산 시각부터. 그 인물이 여는 건물에 필이 자동으로 오면 그 전에 연다 (RL11-2). 안 맞으면 레일 쪽을 고친다
3. 단계에서만 강제할 것은 단계 노드(`stage_force` 또는 단계 조건 `cond`), 늘 하는 것은 일반 강제 노드로 (RL12)
4. 대사는 단계별 차이를 `?` 분기로 — 같은 `talk_id`
5. 그 인물이 나오는 레일 구간의 `_note`를 고친 내용에 맞춘다 / 정적 검사(RL14-1)를 돌릴 수 있게 되면 돌린다

- 파일: `csv_edited/rail.csv` · 플레이어 행동 `turn_back` · `hurry` · `approach`(자동 이동으로 인물에게 다가가 말 걸기) · `break_pencil`(단계 2 집중 모드 `act:`) · `bar_rampage` (`player_action.csv`) · 묶음 `stage_force` (`tpl.csv`) · 단계 노드 예 `npc_003`(리타)·`npc_003_trg`(`dinner_talk`)
- 변수: `rail_stage` · `free_play` · `bookmark_saved` (`variable.csv`)
- 상수: `rail_stuck_min` (RL13)
- 시험 목록: `rail_test.csv` (RL14-4, 형식만 · 만들지 않음) · 봇 시험 `game/tests/test_rail` · 기준표 `tools/verify/report/rail_bot.md`

---

## 7. 대화 시스템

### 7.1 노드의 대화 컬럼 — `talk_id` / `overhear_id` ✅
대화를 "플레이어가 참여하는가"로 나눈다.

| 컬럼 | 성격 | 강제 실행하는 행동 | 그 외 행동 |
|---|---|---|---|
| `talk_id` | **참여** — 플레이어가 대화 (그래픽 노블, 시간 정지) | `interrupt` 등: 노드가 이 대화를 실행 | 진행 중 플레이어가 말을 걸면 실행 |
| `overhear_id` | **엿듣기** — 플레이어가 듣기만 함 | NPC끼리 `talk`: 이 대화가 실행됨 | 진행 중 들리는 혼잣말 |

- NPC끼리의 대화는 **플레이어 유무와 관계없이 로직상 항상 진행**된다. 플레이어가 근처면 들릴 뿐.
- `talk` 행동의 대상은 NPC만. 플레이어에게 거는 대화는 `interrupt`.

```
루시 시트 (주관자)
action | target | overhear_id        | talk_id
talk   | claire | ov009_claire_gossip | tk009_claire_join   ← 엿듣기 / 끼어들기

낸시 시트
action | target            | overhear_id  | talk_id
move   | house_nancy_front | mo015_hum | tk015_walk   ← 혼잣말 / 말 걸기
```

### 7.2 엿듣기 두 단계 ✅

| 단계 | 화면 | 시간 | 진입 |
|---|---|---|---|
| 말풍선 | 3D 화면 위 말풍선 | 흐름 | 근처에 가면 자동 |
| 그래픽 노블 | 그래픽 노블 화면 | 정지 | 플레이어가 "엿듣기" 실행 |

- **읽은 만큼 시간이 흐른다**: 그래픽 노블에서 나올 때 `노드 시간 × 읽은 퍼센트`만큼 경과 → 빨리 읽든 천천히 읽든 결과 동일 (결정성)
  - 예: 10분짜리 대화를 30%에서 시작해 80%까지 읽고 나옴 → 5분 경과, 남은 20%는 다시 말풍선
- **도중 진입**: 현재 퍼센트의 대사부터 보인다 (앞부분은 놓침). 말풍선으로 이미 본 대사는 흐리게 앞에 표시
- **끼어들기**: 그래픽 노블 엿듣기 화면의 "끼어들기" → `talk_id` 대화로 전환. 이후 처리는 7.3 DC6
- **혼잣말**: 짧은 것은 말풍선만. 대사 시트 `opt`에 `novel`이 있는 것만 진입 (7.8)
- **동시에 여러 대화**: 말풍선은 모두 표시, 그래픽 노블 엿듣기는 가장 가까운 대화 하나
- **들키기** ✅ — 아래 OH

**엿듣기 들키기 (OH)** ✅ — 목격자 판정(5.5)과 같은 틀 (은신 대 관찰력 · 문턱 · 미리 보여 줌)

| # | 규칙 |
|---|---|
| OH1 | **그래픽 노블 엿듣기에 들어갈 때만** 판정. 말풍선으로 듣는 것은 판정 없음 (같은 공간(RM9)이면 누구나 들음) |
| OH2 | 판정하는 사람 = **그 대화의 참여자** (혼잣말은 말하는 사람). 같은 장소의 다른 사람은 판정 안 함 |
| OH3 | **알아챔 수치** = 참여자 최종 `perception` − `witness_talk_pen`(대화 중 산만, WT4) + 대화의 `secret` → 필 최종 `stealth`보다 크면 알아챔 |
| OH4 | **비밀도** `secret=N`: 대화 시작 줄 `opt` 칸 (7.8), 비우면 0 |
| OH5 | **미리 보여 줌**: [엿듣기] 버튼 옆 참여자 얼굴 아이콘 🟢/🔴 (WT6). 빨강이어도 들어갈 수 있음 |
| OH6 | **알아채면** 들어가는 순간 대화가 끊김 → **내용을 하나도 얻지 못함** (`mem`·일지 없음). 참여자 내장 반응 `caught_listening` → bark `{npc}_noticed` + `rel(self, phil, trust) +cfg.listen_trust` (`self` = 알아챈 참여자) |
| OH7 | 그 대화 노드는 실패 코드 **`overheard`** → `fail` 분기 (자리를 옮겨 이야기함, 필에게 따지러 옴 등). 비우면 4.8 기본 처리 |
| OH8 | `saw(참여자, eavesdrop)` 기록 → 트리거에서 사용 (5.5 WT8) |
| OH9 | 들어가는 분의 시작 상태로 판정 (TR13). 참여자마다 따로, **한 명이라도** 알아채면 OH6 |
| OH10 | 자는 사람의 잠꼬대(혼잣말)는 판정 안 함 |
| OH11 | **비밀 대화는 말풍선으로 안 들림**: `secret`이 1 이상인 대화는 말풍선에 「(소곤소곤……)」만 보이고, **내용과 기억은 그래픽 노블로 들어가야만** 얻음 (OH1의 판정을 거쳐야 비밀을 얻게). `secret` 0(비움)인 `novel` 대화는 말풍선으로도 다 들림 |
| OH12 | **비밀도 기준**: 일상 0 · 사적 20 · 비밀 40. 들킨 뒤 노드는 기본 처리(`fail` 칸을 비워 다음 행 = 원래 일정 그대로) — 루틴을 흔들지 않음. 더 큰 반응이 필요하면 트리거가 `saw(참여자, eavesdrop)`로 (OH8) |

```
수송차 앞 11:30 — 브루스(관찰력 30) · 프랭크(관찰력 60), 대화 ov011_truck opt: novel / secret=20, 필 은신 45
  프랭크 60 − 30 + 20 = 50 > 45 → 🔴 / 브루스 30 − 30 + 20 = 20 ≤ 45 → 🟢
→ 지금 엿들으면 끊기고 프랭크가 알아챔 (bk007_noticed · 신뢰 −10 · 노드는 기본 처리로 검사 계속)
→ 은신 50 이상 (돈가방 털기 성공마다 +3 · 어두운 외투 +10, 5.2) 이면 성공 → mem.frank_crush
```
- 상수: `listen_trust`

### 7.3 대화 시간 — 노드가 시간의 주인 ✅
**원칙: 대화 내용을 고쳐도 루틴 시간은 변하지 않는다.** 정확한 종료 시각과 나비효과 통제가 말풍선 속도보다 우선.

| 항목 | 규칙 |
|---|---|
| 시간의 주인 | **노드.** `talk`는 `duration` 또는 `end` 필수 |
| 분기 판정 | **`talk` 노드 시작 시 한 번.** 그 순간의 상태로 경로 확정 (NPC끼리 대화에는 선택지 없음) |
| 시간 배분 | 확정된 경로의 대사에 0~100% 배치 → 노드 시간에 맞춰 늘이거나 줄임 |
| 퍼센트 입력 | 중요한 대사에만 입력, **빈칸은 글자 수 비율로 자동 배분** |
| 말풍선 속도 | 경로·노드 시간에 따라 달라질 수 있음 (감수) |

**조건 분기**: 대화 안의 분기는 `ctl`의 **`?` 조건 묶음** (7.7). 위에서부터 첫 번째로 `cond`가 참인 갈래를 고르고, **맞는 갈래가 없으면 묶음을 건너뜀** (빈 `?` = 그 외. 없으면 파이썬 경고)

**주의 사항과 보완**

| # | 주의 사항 | 보완 |
|---|---|---|
| DC1 | 대화 효과(변수 변경)가 대사 시점에 적용되면, 대화를 고칠 때 효과 시각도 바뀜 | NPC끼리 대화에서 세상을 바꾸는 효과는 **`talk` 노드가 끝날 때 한꺼번에** 적용. 플레이어 기억(`mem`)은 대사를 듣는 순간 획득 |
| DC2 | 시작 시 경로가 확정되므로 도중 상황 변화가 반영되지 않음 | 도중 변화는 **트리거가 `talk` 노드를 끊고 새 노드로** (예: `near(phil, lucy)` → 화제 돌리기). "들키기"도 이 방식 |
| DC3 | 경로마다 퍼센트가 모순될 수 있음 | 파이썬이 **모든 경로를 펼쳐** 경로별로 퍼센트 증가 검사. 경로 수가 많으면 대화를 나누라고 경고 |
| DC4 | 말풍선 속도의 극단 (너무 빠름/느림) | 파이썬이 경로별 **실제 1초당 글자 수** 보고 + 경고. 대사 사이에 **침묵 대사**(대사 칸을 비움, 동작만 — 7.8) 삽입 가능 |
| DC5 | `end` 슬롯은 시작이 늦으면 짧아짐 | 대화마다 **최소 진행 시간**. 남은 시간이 그보다 짧으면 `overtime` 실패 |
| DC6 | 끼어들기 후 남은 시간 | 기본: **원래 대화가 시간에 맞춰 이어짐** (흐른 만큼 건너뛰고 그 위치부터 말풍선). 끼어든 대화 결과로 "끝냄"(남은 시간은 함께 있는 동작만) / "실패" 지정 가능 |
| DC7 | 혼잣말을 긴 노드에 맞춰 늘이면 어색함 | 퍼센트 배분은 **`talk` 노드에만**. `stay`·`move`의 혼잣말은 **자기 길이로 재생** + 반복/1회 지정 |
| DC8 | 그래픽 노블 엿듣기 | 퍼센트가 노드 시간 기준이므로 "읽은 퍼센트 = 흐른 시간" 규칙 그대로 |
| DC9 | 조건에 맞는 `?` 갈래가 없음 | 묶음을 건너뛰고 `--` 다음 줄로. 빈 `?`(그 외)가 없으면 파이썬 경고 (7.7) |

### 7.4 기억 획득 ✅
- 엿듣기 **두 단계 모두** 기억(`mem`)을 얻을 수 있다. 얻을 때 화면에 알림 — 단 **비밀 대화(`secret` ≥ 1)는 그래픽 노블로만** (7.2 OH11)
- 엿듣기는 **플레이어의 기억만** 바꾸고 NPC 세계는 바꾸지 않는다 → 결정성 유지
- 기억은 대사를 듣는 순간 획득 (NPC 세계를 바꾸는 효과는 노드 종료 시 — 7.3 DC1)

### 7.5 `bark` / 들리는 범위 ✅

**`bark`와 `overhear_id` 둘 다 유지**

| | `bark` | `overhear_id` (머무는·이동 노드) |
|---|---|---|
| 언제 | 특정 순간 **한 번** | 노드 **진행 동안** |
| 쓰는 곳 | `bark` 행동(0분), `bark` 트리거 (4.12) | 노드의 `overhear_id` 칸 |
| 길이 | 한두 마디 | 여러 줄, 자기 길이로 재생 + 반복/1회 (7.3 DC7) |
| 그래픽 노블 엿듣기 | 불가 (말풍선만) | `opt`에 `novel`이 있으면 가능 (7.2) |

**들리는 범위**

| 구분 | 기준 | 영향 |
|---|---|---|
| 판정 (로직) | **같은 공간** (RM9: 같은 장소 + 열린 통로로 바로 이어진 장소, 이동 중이면 같은 길) | 기억 획득(7.4), 일지(4.13 JN1), `talked()` |
| 연출 (3D) | **실제 거리** | 가까우면 또렷·크게, 멀면 흐리게, 너무 멀면 "…" |

- 장소 안 어디에 서 있든 판정 결과가 같음 (결정성)
- 넓은 장소에서 거리가 판정에 중요해지면 장소를 쪼갬 (4.14 SP1)
- 그래픽 노블 엿듣기의 "가장 가까운 대화 하나"(7.2)는 플레이어의 입력 선택 → 3D 거리 사용해도 로직 무관

### 7.6 노드 진행 중 플레이어 말 걸기 ✅
- **대화마다 정해진 분이 흐른다**: **경로별 소요 시간(분)** = 대사 줄 수로 자동 계산 또는 `opt`의 `minutes=` (7.8 DT1~DT3) → 대화를 마치면 그만큼 한 번에 경과 (0분이면 나비효과 불가, 실제 읽은 시간이면 결정성 위반)
  - 예: `tk015_work` 끝까지 3분 / 중간에 "그만 가볼게" 1분

**그 시간 동안의 노드 — `action.csv`의 `player_talk`**

| 값 | 의미 | 행동 예 (기준은 `action.csv` `player_talk`) | 예 |
|---|---|---|---|
| `absorb` | 대화 시간이 **노드 시간에 포함**, 노드는 원래 시간에 끝남 | `stay` `wait_until` `command` `end` `follow` `talk`(끼어들기) `join`(대기) `gather` | 낸시 근무 중 3분 대화 → 근무는 그대로 13:00 종료 |
| `pause` | 대화 동안 **노드 정지**, 그만큼 늦어짐 | `move` `seek` 아이템 행동 | 출근하는 네드를 5분 붙잡음 → 도착 5분 지연 → 마감 넘으면 `overtime` |
| `block` | 말 걸기 불가 | `escort` `interrupt` `scene` `sleep` `fight` | |
| `none` | 해당 없음 (0분 행동) | `set` `branch` 등 | |

- `pause` = 필이 누군가를 붙잡아 일정이 어긋나는 **나비효과의 핵심 도구**
- `absorb`에서 대화가 노드 끝을 넘기면 대화가 끝나는 순간 노드 종료 → 다음 노드가 `start`를 놓치면 `late` (결정적)

| # | 규칙 |
|---|---|
| PT1 | `talk_id`가 없거나 `block` → **거절 `bark`** (캐릭터별 기본 `bk{nnn}_busy`, 7.8 ID4, 파이썬 존재 검사) |
| PT2 | 공동 구간 중 → 주관자 노드의 `talk_id`, 시간 처리도 **주관자 노드의 `player_talk`**, 참여자도 함께 (GC4) |
| PT3 | NPC끼리 `talk`에 끼어들기 → 7.3 DC6 (원래 대화가 시간에 맞춰 이어짐 = `absorb`) |
| PT4 | 대화 중 트리거·로직 정지 (4.12 TR13-5), 대화 효과는 **대화가 끝나는 순간** 적용 |
| PT5 | 대화가 실패 출력 (FD1) → 그 노드 `fail` |
| PT6 | 다시 말을 걸 때의 내용 차이는 `?` 조건(`talked(id)`)으로 (7.7) |

### 7.7 대사 흐름 표기 — `ctl` 컬럼 ✅
대사 시트에서 **블록 이름 대신 "선택지 아래 줄 = 그 선택지의 대답"**으로 흐름을 정한다 (Ink·Yarn 같은 개요 방식). 대부분의 줄은 `ctl`이 비어 있고, 이름은 **점프 도착점과 바깥에서 참조하는 선택지에만** 붙인다.

| `ctl` | 뜻 |
|---|---|
| (비움) | 대사 한 줄, 위에서 아래로 진행 |
| `*` / `*이름` | **선택지**. 같은 단계 `*`가 연달아 나오면 메뉴 하나. 선택지 줄의 말하는 사람 = 필 |
| `**` / `**이름` | 선택지 안의 선택지 (2단계, **최대 2단계**) |
| `?` | **조건 묶음** — 위에서부터 첫 번째로 `cond`가 참인 것 실행. `cond`가 빈 `?` = 그 외. 참인 것이 없으면 묶음을 건너뜀 (7.3 DC9) |
| `--` | **가장 안쪽의 열린 묶음을 닫음** → 점프하지 않은 갈래는 이 줄 다음으로 합류 |
| `=이름` | 점프 도착점 (그 줄에 대사도 같이 쓸 수 있음) |
| `->이름` / `->end` / `->back` / `->fail:코드` | 점프 / 정상 종료 / 원래 화면으로 (교환 화면에서 연 대화, SH10) / 실패 종료 (FD1 → 노드 `fail`) |

**범위 규칙**
- 선택지(또는 `?`)의 대답 = 바로 아래 줄부터 **다음 같은 단계 `*`(`?`), `--`, 대화 끝 중 먼저 오는 곳** 전까지
- 대답이 끝나면 그 묶음을 닫는 `--` 다음 줄로. **묶음 뒤에 공통 대사가 있으면 `--` 필수** (없으면 그 대사가 마지막 갈래의 대답으로 읽힘)
- 경로를 따라 모은 효과는 대화가 끝날 때 적용 (`->fail`이어도 지나온 효과는 적용), `mem`은 듣는 순간 (7.4)
- **빈 그 외**: 말하는 사람·대사·동작이 모두 빈 `?` 줄은 **대사가 아님** — 아무것도 재생하지 않고 `--` 다음으로 (조건이 거짓이면 일부러 아무것도 하지 않음을 표시, DC9 경고를 피함 · 예: `dlg_003` 루프 증명의 사람별 묶음). 침묵 대사(7.8 `text`)는 `anim`이나 말하는 사람이 있는 줄
- **`?` 중첩 불가**: `?` 갈래 안에서 `?` 묶음을 다시 열 수 없음 (새 묶음인지 다음 갈래인지 구분되지 않음) → 갈래 안에서 조건이 더 필요하면 `->이름`으로 묶음 밖에 점프해 차례 묶음으로 (예: `dlg_003` `=quick`)

**예시 — 낸시 (`tk015_work`)** — `csv_edited/dlg_015.csv`
```
행 | ctl      | cond                             | speaker | text                          | 효과·기억
1  | ?        | talked(tk015_work)          | nancy   | 또 왔어요? 저 바빠요.
2  | ?        |                                  | nancy   | 어머, 처음 뵙는 분이네요?
3  | --       |
4  | =ask     |                                  | nancy   | 무슨 일이세요?
5  | *praise  |                                  |         | 오늘 정말 멋져 보이세요.        | locked phil.charm < 40 (매력이 모자라면 회색, CH2)
6  |          |                                  | nancy   | 어머, 정말요? 호호.            | nancy.mood +10 / rel(nancy, phil, affinity) +10
7  | *school  |                                  |         | 어느 학교 나오셨어요?
8  |          |                                  | nancy   | 그건 왜 물어요?
9  | **close  | rel(nancy, phil, affinity) >= 30 |         | 친해지고 싶어서요.
10 |          |                                  | nancy   | 그러니까…… 링컨 간호학교요.
11 | **       |                                  |         | 아, 아니에요. 다른 얘기 할게요.
12 | ->ask    |
13 | --       |                                              ← 2단계 메뉴 닫힘
14 |          |                                  | nancy   | 아무튼 저 일하러 가야 해요.
15 | *rude    |                                  |         | 간호사가 왜 이렇게 불친절해요?
16 |          |                                  | nancy   | 뭐라고요?!                     | rel(nancy, phil, affinity) -20
17 | ->fail:dlg_rejected
18 | *duty    | !chose(tk015_work, duty)         |         | 간호사 일은 힘들지 않아요?      ← 한 번만 (CH10)
19 |          |                                  | nancy   | 힘들죠. 지난주엔 할아버지가 사탕이 목에 걸렸거든요.
20 |          |                                  | nancy   | 뒤에서 안고, 주먹을 명치에 대고, 위로 확 밀어 올려요. | mem heimlich_known
21 | ->ask
22 | *        |                                  |         | 그만 가볼게요.
23 | ->end
24 | --       |                                              ← 1단계 메뉴 닫힘 (5·7행 갈래 합류)
25 |          |                                  | nancy   | 그럼 이만.
```

**선택지 이름과 `chose()`**
- 이름 = 대화 **바깥에서** "필이 무엇을 골랐는지" 알아야 할 때 붙이는 이름표. `chose(대화 id, 선택지 이름)` (4.5)은 이 루프에서 그 선택지를 골랐으면 참
- 쓰는 곳: NPC 트리거 (`chose(tk015_work, praise)` → 다음에 만나면 낸시가 먼저 인사) / 다른 NPC 루틴 `branch` (`chose(tk015_work, rude)` → 프랭크에게 불평) / 다른 대화의 `?` 조건 / 미리보기 보고서
- 이름 없는 `*` = 바깥에서 알 필요 없는 선택지. 이름은 **대화 안에서만** 중복 금지. 루프를 넘어 기억하려면 효과에 `mem` (`mem.nancy_praised = TRUE`)

**선택지 조건 — 숨김과 회색** ✅

**원칙 — 숨김과 회색** (사용자 결정 2026-12-12): **스포일러가 될 수 있는 것은 숨기고**(모르는 지식·사건의 존재를 알려 주는 선택지·행동), **플레이어에게 시도해 보기를 권하는 방향**(스탯·돈·도구를 갖추면 열리는 것)은 **회색으로 보여 줌**. → 지식(`mem`)·사건 상황은 `cond`(숨김), 능력·소지금·도구는 `locked`(회색)에 쓰는 것이 기본

| # | 규칙 |
|---|---|
| CH1 | 선택지 줄(`*`·`**`)의 **`cond`가 거짓이면 숨김** — 메뉴에 나오지 않음 (예: 시집을 안 읽었으면 멋진 연설 선택지가 없음) |
| CH2 | **`locked`의 조건 중 하나가 참이면 회색** — 보이지만 고를 수 없음. 문법 = `조건 ? bark id`를 ` / `로 나열 (bark 생략 가능). **처음 참인 것의 bark**가 회색 선택지 아래 필의 속마음으로 뜸 (예: `phil.speech < cfg.speech_broadcast_min ? bk001_speech_low`). `player_action`의 `locked`와 같은 문법 (5.1) |
| CH3 | `locked`는 **선택지 줄에만** — 다른 줄에 쓰면 오류 |
| CH4 | 한 메뉴의 선택지가 **모두 숨겨지면** 메뉴를 건너뜀 (`?` 묶음의 DC9와 같음). **회색만 남는** 메뉴는 고를 것이 없어 경고 → 빈 `*`(떠나기 등)를 함께 두기 |
| CH5 | 회색 선택지를 눌러도 시간은 흐르지 않음 (대화 중 화면 시간 정지, 7.3) — 속마음만 다시 보여 줌 |

**원칙 — 기억은 선택지를 더한다** ✅ (사용자 결정 2026-12-16 · 대사를 쓰고 선택지를 만들 때 **항상** 이 표로 점검)

루프를 넘어 남는 것은 필의 기억(`mem`)뿐이고 세상은 매일 처음으로 돌아간다. 그래서 기억이 쌓이면 **필이 할 수 있는 말(선택지)이 하나씩 늘어날 뿐**, 이미 있던 선택지가 바뀌거나 NPC가 기억하는 듯 반응하지 않는다.

| # | 규칙 |
|---|---|
| CH6 | **`mem`은 선택지를 더하기만** — 선택지 `cond`의 `mem`은 "알면 보임"(`mem.x`, `mem.n >= k`) 방향으로만 씀. **`!mem.x`(알면 사라짐)로 기존 선택지를 숨기거나 다른 선택지로 바꿔치지 않음** (예: 낸시 `tk015_promise` — 들이대는 `*classmate`는 `mem.nancy_info`면 늘 보이고, 부담 없는 `*yes`는 `mem.nancy_wrong`이면 **함께** 더해짐). 한 번 고르면 끝나는 선택지는 그 루프의 `!chose()`로 숨김 (CH10) |
| CH7 | **NPC는 매 루프 처음** — NPC가 말하는 `?` 갈래의 조건에 `mem`을 쓰지 않음. NPC 반응을 가르는 것은 **그날 일어난 일**(그날 변수 · `chose()` · `talked()` · `rel()` · `saw()` · 시각 · 장소)과 **필이 고른 선택지**뿐 (예: 루시 `tk009_night` — 루시는 매번 같게 시작, 필의 횟수 `mem.lucy_nights`는 더 깊은 질문 선택지만 더함) · 예외: **레일 상태** `mem.rail_stage`·`mem.free_play` (튜토리얼이 정하는 장면 · 자유 이후인가, 6.6) |
| CH8 | **필이 기억을 쓰는 말도 선택지로** — 필의 대사가 `mem`으로 저절로 바뀌지 않음. 기억을 꺼내는 말(정답 맞히기 · 비밀 짚기 · 고백 내용)은 선택지로 더해 **플레이어가 고름** (예: 마사 `tk005_quiz` `*answer` · 리타 `tk003_breakfast` 루프 증명 `*nancy`… · `tk003_night` 고백 `*sorry`·`*help`) · 예외: **필 혼자 듣는 말**(혼잣말 `mo` · 속마음 · 필 bark)은 `mem`·횟수로 무거워져도 됨 (기억을 보여 주는 장치) |
| CH9 | **처음 듣는 반응** — 필이 루프 지식을 꺼내면 NPC는 처음 듣는 사람으로 반응 ("그 얘기, 제가 했었어요?" · "어머, 그걸 어떻게……?") |
| CH10 | **`chose()`는 고르는 즉시 참** — 같은 대화 안에서도. 한 번만 고르는 선택지 = `!chose(이 대화, 이름)` · 고른 수 세기 = `count(chose(…), …)` · `->이름`으로 메뉴 앞(`=이름`)에 되돌아가 고르고 남은 선택지를 다시 보여 줄 수 있음 (예: 루프 증명 `=pick`) |
| CH11 | **대사 밖에도 같은 원칙** — 루틴 `branch`·NPC 트리거·이벤트 조건·상점 진열(`shop_item.cond`)에서 **NPC가 스스로 하는 행동**(먼저 말 걸기 · NPC bark · 물건 꺼내 팔기 · 따라오기)은 필의 `mem`으로 켜지지 않고 **그날 필이 고른 것·한 일**(`chose()` · `talked()` · 그날 변수)로만 켜짐. **필의 행동·말을 저절로 일으키는 트리거**(기억이 모이면 필이 증거를 쏟아냄 등)도 두지 않고 대화 선택지로. 예외: 필 혼자 듣는 bark(`bk001_`, 말하는 사람 필)는 `mem` 조건의 NPC 트리거로 띄워도 됨 (예: 루시 `blessed` → `bk001_blessed_lucy`) · 레일 상태 (CH7) |

**단점과 보완**
| 단점 | 보완 |
|---|---|
| 들여쓰기가 없어 2단계 범위가 잘 안 보임 | 단계별 색칠 (구글 시트 조건부 서식, 지시 후) / 최대 2단계, 더 깊으면 대화를 나누라고 경고 |
| `--`를 빠뜨리면 공통 대사가 마지막 갈래에 들어감 (오류가 아니라 의미 변화) | 파이썬 미리보기 보고서로 경로 펼치기 + 의심 패턴 경고 |
| 행 순서가 의미 → 정렬하면 깨짐 | 루틴 시트와 같은 성질. "정렬 금지" 안내, 순서가 크게 바뀌면 경고 |
| `->` 남용 시 흐름이 얽힘 | "메뉴로 돌아가기·합치기" 정도로 권장, 많으면 경고 |
| 오타 (`- >`, `*  urgent`) | 모르는 기호·없는 도착점·닫히지 않은 묶음 → 파이썬 오류 |


### 7.8 대사 시트 — `dlg_{nnn}` ✅
**대사 작성 기준** — 말높이·호칭은 `character/_speech.md`, 인물 말투는 `character/{id}.md`, 만드는 순서는 `character/_guide.md` 4장. 말줄임은 "……"

**설정 파일 없음** — 대화 설정은 대사 시트 안 **대화 시작 줄의 `opt` 칸**. 전체 대화 목록(대화 id → 시트)은 파이썬이 자동으로 만들어 보고서·`data/`에 넣음

**시트**
| 대상 | 시트 | 조각 (선택) |
|---|---|---|
| NPC | `dlg_{nnn}` (`dlg_015` 낸시) | `dlg_015_work`, `dlg_015_romance` |
| 이벤트 | `dlg_e{nnn}` (`dlg_e001` 마못 행사) | `dlg_e001_speech` |

- 두 사람이 함께 하는 대화는 **주관자**의 시트·번호 (루시 → 클레어 수다 = `ov009_claire_gossip`)
- 이벤트 대사는 이벤트 시트에 (참여자가 빠져도 이벤트는 계속되므로, 4.10)

**대화 id = `{종류}{nnn}_{이름}`** (이벤트는 번호 앞에 `e`)
| 접두어 | 종류 | NPC 예 | 이벤트 예 | 시간 |
|---|---|---|---|---|
| `tk` | 필과의 대화 (`talk_id`, `interrupt`, `closed_talk`) | `tk015_work` | `tke001_…` | 줄 수 자동 계산 (DT) |
| `ov` | NPC끼리 대화 (엿듣기) | `ov009_claire_gossip` | `ove001_speech` | 노드 시간에 퍼센트 배치 (7.3) |
| `mo` | 혼잣말 (`overhear_id`) | `mo015_hum` | `moe001_…` | 자기 길이 (7.3 DC7) |
| `bk` | 한두 마디 | `bk015_busy` | `bke001_…` | 0분, 말풍선만 |

| # | 규칙 |
|---|---|
| ID1 | 이름은 영문 소문자·숫자·`_` (1.3) |
| ID2 | **접두어 = 종류** → `kind` 컬럼 없음 |
| ID3 | id의 번호 ≠ 시트 번호 → 오류 (`dlg_015`에 `tk009_…`) |
| ID4 | **bark 참조**: `{target}_hit`처럼 쓰면 파이썬이 `bk{대상 번호}_hit`으로 바꿔 찾음 (네드 6번 → `bk006_hit`). 거절 bark 기본 = `bk{nnn}_busy` (PT1) |
| ID5 | **내장 반응 bark** = `bk{반응한 사람 번호}_{이름}`. 문서의 `{target}_`·`{witness}_`·`{npc}_`·`bk{nnn}_`는 모두 "반응한 사람"의 번호로 바뀜. 이름: `hit` 맞음(PA8) · `caught` 훔치다 들킴(ST8) · `saw` 범행을 봄(WT7) · `woken` 깨워짐(WT11) · `noticed` 엿듣기를 알아챔(OH6) · `sleeper` 내 침대에 누운 필(SL7) · `busy` 말 걸기 거절(PT1). **적용 범위**: NPC(`npc`)는 `busy`·`hit`·`woken`·`caught`·`saw`·`sleeper` 모두 (`noticed`는 그래픽 노블 엿듣기 대화가 생기면) / `animal`은 `busy`·`hit`·`woken`만 (목격자 아님 WT1 · 침대 없음) / `player`·`object`는 없음 |

**컬럼**
```
dlg, opt, ctl, cond, locked, speaker, text, sound, voice, face, anim, pct, time, mem, effect, journal, _note
```
| 컬럼 | 뜻 |
|---|---|
| `dlg` | 대화 id. **채워진 줄 = 대화 시작**, 비우면 위 대화에 이어짐 |
| `opt` | 대화 설정 (시작 줄만, ` / `로 나열) — `min=3` 최소 진행 시간(`ov`) / `minutes=5` 모든 경로 고정(`tk`) / `loop` 반복 재생(`mo`, 비우면 한 번) / `novel` 그래픽 노블 엿듣기 가능(`ov`·`mo`) / `secret=20` 비밀도 — 엿듣기 들키기 판정에 더함 (`novel`인 대화, 비우면 0, 기준 0·20·40, 7.2 OH4·OH12) · 1 이상이면 말풍선엔 「소곤소곤」만 (OH11) |
| `ctl` / `cond` | 흐름 표시 (7.7) / `*`·`?` 줄의 조건 — 선택지 줄은 거짓이면 숨김 (CH1) |
| `locked` | 선택지 줄의 회색 조건 `조건 ? 필 bark` 나열 (7.7 CH2~CH5) |
| `speaker` | 말하는 사람 (DE1·DE3, 선택지 줄은 `phil`) |
| `text` | 대사. **비우면 침묵 대사** (`anim`만, 7.3 DC4). 한 줄짜리 `bk`는 시작 줄의 `text`만 쓰면 끝 (DE6) |
| `sound` | 배경음·효과음 이름. **그 줄에서 시작해 대사와 동시에** 깔림. 비우면 앞 소리 계속, `stop` = 끔. 대화(노드)가 끝나면 멈춤. 엿듣기·`bark`는 말하는 사람 위치에서 나서 같은 공간(RM9)에서만 들림 (예: 라디오 `ov002_morning`) |
| `voice` | 그 줄의 목소리(더빙) id. **비우면 글자만**. 녹음할 때 `{대화 id}_{nn}`(대화 안 줄 순서, 예: `ov002_morning_01`)로 채우고 파일은 `voice/{id}`. **id는 있는데 파일이 없으면 글자만 나오고 멈추지 않음** → 녹음된 줄부터 차례로 넣을 수 있음. id를 칸에 직접 적는 이유: 줄을 끼워 넣어도 목소리가 밀리지 않게 |
| `face` / `anim` | 그래픽 노블 표정 (DE2) / 3D 동작 |
| `pct` | `ov` 대화의 시간 위치 0~100 (빈칸은 글자 수로 자동 배분, 7.3) |
| `time` | 이 줄의 분을 직접 지정 (DT2) |
| `mem` | 듣는 순간 얻는 기억 (bool 키, 7.4). 횟수 기억(int `mem`)은 `effect` 칸에 `mem.x +1` (대화가 끝날 때) |
| `effect` | 효과 (PA2 표기, 대화가 끝날 때 적용) |
| `journal` | 일지 (4.13 JN9~JN15) |

- 다국어(`text_eng` 등)는 나중에 로컬라이징 논의에서 (8장)

**시트 나누기**
| # | 규칙 |
|---|---|
| DS1 | 대화 하나는 **시트 하나 안에만** (두 시트에 걸치면 오류) |
| DS2 | 같은 인물의 모든 조각 시트를 통틀어 대화 id 중복 금지 |
| DS3 | 조각은 선택 — 처음엔 `dlg_015` 하나, 길어지면 주제별로 나눔 |
| DS4 | 파이썬이 `dlg_015`로 시작하는 시트를 모두 합쳐 읽음 |

**시간 — `tk` 대화**
| # | 규칙 |
|---|---|
| DT1 | 경로 시간 = 지나간 **대사 줄 수 ÷ `dlg_lines_per_min`** (올림, 최소 1분). 선택지 줄도 한 줄, `ctl`만 있는 줄(`--`·`->`)은 세지 않음 |
| DT2 | `time` 칸에 숫자가 있는 줄은 자동 값 대신 그 분 (예: "(함께 산책한다)" 침묵 대사에 10) |
| DT3 | `opt`의 `minutes=N` → 모든 경로를 N분으로 고정 (`place_link`의 `fixed`와 같은 생각) |
| DT4 | 지난번 대비 경로 시간 변화 → 파이썬 변경 보고 |

**편의 기능**
| # | 기능 |
|---|---|
| DE1 | `speaker` 비움 = 위와 같음 |
| DE2 | `face` 비움 = 그 인물의 직전 표정 유지 |
| DE3 | NPC 시트의 `ov`·`mo`·`bk` 기본 말하는 사람 = 시트 주인. **이벤트 시트는 기본값 없음** → 대화 첫 줄 `speaker` 필수 (비면 오류), 이후는 DE1 |
| DE4 | 파이썬 미리보기 보고서 — 대화를 나무 모양으로 펼쳐 경로마다 시간·효과·기억·일지 |
| DE5 | 구글 시트 보조 — `speaker`·`face`·`ctl` 드롭다운, 단계별 색칠, 오류 강조 (구글 시트 작업 지시 후) |
| DE6 | 한 줄 `bk`는 시작 줄 `text`만 |

**예시** — `csv_edited/dlg_015.csv` (낸시), `csv_edited/dlg_012.csv` (프레드)

---

## 8. 미정 사항 ❓

**데이터 공통**
- [ ] ⏸ 다국어 (**사용자가 다시 꺼낼 때까지 보류**): `*_eng` 유지 / `string.csv` 분리 · 대사 시트 영문 칸 · 일지 문장 · 화폐 표시 (MO2)
- [ ] ⏸ 구글 시트 다운로드 — ③ 시트 시스템 때 / 파이썬 변환 스크립트 — **Godot 진행에 맞춰 `csv_edited/` 기준으로 만드는 중** (`tools/convert/` · 검사 목록은 부록 D · 진행 `md/godot.md`, 2026-12-17)

**장소**
- [ ] `place_link.csv` 값 — 맵 제작 후 Godot 도구로 (지금 값은 모두 임시, 3.2)
- [x] 거리 구역 → 만들지 않음 (차 = 움직이지 않는 장소 VH, 수송차는 피아노학원앞, 나무는 공원, 2026-12-01). 차에 뛰어들기 → 욕조 토스터로 대체 (SD `toaster_bath`, 2026-12-05)
- [x] 시계탑 → 교회 `church_tower`(종탑) / 숙소거실 → 만들지 않음, 퀴즈 TV는 숙소 로비 (2026-12-01, plan.md 3장)
- [x] 지도에 마못굴·마을밖 출구·교회·잡화점·거스집 → `map/layout.json`에 모두 있음 (사용자 배치, 2026-12-03)

**루틴·데이터 미완**
- [x] `character.csv`의 `bed` — `spot.csv`의 `bed_` spot으로 채움 (2026-12-03, SP16)
- [x] 라디오 루틴·트리거 (`npc_002`, `npc_002_trg`, 대사 `dlg_002`) — 6.3 WK4·WK13·WK14 (2026-12-11, 첫 루틴 시트)
- [x] 큰 이벤트 `event_001`(행사)·`event_002`(파티, 트리거 `event_002_trg`)·`event_003`(결혼식) + 대사 `dlg_e001`~`dlg_e003` (2026-12-12)
- [x] 예배당 `church`는 처음 `locked` — 사무엘 루틴이 아침에 열고 밤에 잠가야 결혼식·파티(교회 홀)에 들어갈 수 있음 (`event_003` 때 발견) → 사무엘 `npc_020`이 아침에 열고 밤에 잠금 (⑤)
- [x] `gather`가 실패할 때 먼저 와서 `join`한 참여자 → **바로 `join`의 `fail`, `cancelled`** (GD3) · 열리지 않은 구간의 `release`는 아무 일도 안 함 (GD4) · 모이기 전 자리를 뜨면 (GB7) — `event_003` 실패 분기의 `release` 지움, 라벨 `cancelled` → `called_off` (실패 코드와 같은 이름, 2026-12-16)
- [x] 돈가방 `cash_bag`이 금고(4칸)에 여러 개 쌓일 수 있음 → **허용** (PB13 · 칸 수가 한도 · 밸런스 기준 "한 루프 지출 합 < 500", 2026-12-16)
- [x] 남은 가칭 — 루틴 label `tree_fall`·`tire`·`ice_work`·`choke`·`unload` / bark `bk001_clumsy`·`bk001_darts_drunk`·`bk001_tire_how`·`bk001_tire_nut`·`bk001_safe_why`·`bk001_speech_low` / 대화 `tk013_doubt` — 루틴·대사 단계에서 모두 확정 (⑤·⑥)
- [x] 리타 루틴·트리거 (`npc_003`, `npc_003_trg`) — 레일과 맞물림 RL11, 레일 대화 id를 시간대별로 합침 (2026-12-13)
- [x] 레일 역할 재정리 (2026-12-14) — 레일은 필 쪽만, 필을 이끄는 NPC 행동은 루틴의 단계 노드(RL12) · `gate` 칸 · `late` = `approach`(같은 날 `go` = `auto`로 대체) · 묶음 `stage_force` · 막힘 안전장치 RL13 · 레일 점검 RL14. 리타 단계 노드 반영 / **다른 인물의 단계 노드는 plan.md 7장 "단계 노드 목록"대로 각 루틴 때**
- [x] 레일 단계 = 이동 자유 없음 (2026-12-14) — 이동 구간 `go` = `auto`(RL4-1), `late`의 `approach` 제거, 집중 모드 `act:`(연필), 단계 2·3 귀환 대화 구간에서 중계차 자동 하차, 단계 3 저녁 `return` 구간 추가
- [x] 낸시 루틴·트리거 (`npc_015`, `npc_015_trg`) — 단계 4~6 레일과 맞물림, 자유 레일 `nancy_lunch` 사용 시작 (2026-12-14)
- [x] 레일 점검 도구 — ✅ 정적 검사 D11(RL14-1) · ✅ 봇 시험 `idle`·`ideal`·`wander` + 기준표(RL14-2·3, Godot `test_rail` G4a·G4b 2026-12-18) · ✅ 디버그 화면 레일 표시(RL14-5 일부) · ✅ `chaos` 봇(G6g 2026-12-19 — 시험 목록은 `test_rail.gd` 안) · ✅ 단계·시각 골라 바로 이동(디버그 화면 · 레일 줄 gate·막힘 타이머 RL14-5, 2026-12-19)
- [x] 마못(`npc_018`)과 나머지 NPC의 루틴·트리거·대사 시트 (⑤ 루틴 · ⑥ 대사, 2026-12-16)
- [x] 인물 문서 `character/` (공통 2개 + 인물 21개) · 기존 대사 말높이 점검 A~D (2026-12-13)
- [x] 대사 시트 — ⑥ 대사 묶음 0~8 (참조 대사 누락 0 · 내장 반응 bark, 2026-12-16)
- [x] 컷신 시트 — ⑦ `cutscene.csv` 한 시트에 8개 (CS2, 2026-12-16)
- [x] ⑧ 마무리 — 전체 참조 검사(시트 88개) · 반영함 표시 · 기준을 CSV로 (`CLAUDE.md`), 2026-12-16
- [x] 밸런스 확인 → **현재 플레이에 막힘이 없으면 검수 때 넘어감** (2026-12-17 · 스탯 문턱 18개 검사 막힘 0 · 빠른 걸음은 운동화로만 의도 · 기르는 법 없는 스탯은 추후 추가 가능, 5.2)
- [ ] 플레이 테스트 때: 임시 수치 조정 (운동 피로 +20 · 루프당 성장 +3 · 이동 배율 · 이야기 문턱 등 `config.csv` 임시값)

---

## 부록 A. plan.md에 나중에 반영할 차이

> ✅ 끝 (2026-12-08) — 기록은 [부록 E3](#부록-e-결정-이력번호-대응표)

---

## 부록 B. 추가가 필요해 보이는 인물 (plan.md 정리 때 함께)

> ✅ 끝 (2026-12-08) — 기록은 [부록 E3](#부록-e-결정-이력번호-대응표)

---

## 부록 C. 나중에 이야기에서 채울 것

> ✅ 끝 (2026-12-08) — 기록은 [부록 E3](#부록-e-결정-이력번호-대응표). 남은 초반 레일 대사도 ⑥ 대사에서 끝 (2026-12-16)

---

## 부록 D. 파이썬 검사 목록
각 절에 흩어진 검사를 한곳에 모은 것. **변환 스크립트는 이 표를 그대로 구현**한다 (단계별 구현 현황은 `md/godot.md` 5장). 결과: **오류** = 변환하지 않고 시트·행·컬럼 출력 / **경고** = 변환은 하되 알림 / **보고** = 보고서 파일에 목록 출력

**D1. 형식·참조 (모든 시트)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 타입 (`int`·`enum`·`bool`·`time`) 불일치 | 오류 | 1.1 · 1.2 |
| `id` 중복 / `sheet_num` 중복 (테이블 안) | 오류 | 1.3 · ET1-5 |
| `character`·`event`·`place`·`item`·`shop`·`container` `id` 전역 중복 | 오류 | 1.3 · ET2 · SH3 · BX2 |
| `ref:` 값이 대상 테이블에 없음 | 오류 | 1.1 |
| `sheet_num` 999 초과 | 오류 | SN3 |
| 시트 이름 접두사 없음 / `sheet_num`마다 시트가 정확히 하나가 아님 (필 제외) / 짝 없는 트리거 시트 | 오류 | ET1-2 · ET1-3 · TR1-3 |
| 정의 안 된 `cfg.` / `cfg.`를 `set`으로 바꿈 | 오류 | CF2 · CF5 |
| 아무도 안 쓰는 상수 | 경고 | CF5 |

**D2. 조건식·효과 (`cond`·`effect`·`set`·`phil_wake`·`phil_cap`·`unlock_cond`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 식 문법·괄호 짝 / 정의 안 된 변수·`mem` / 없는 `id` | 오류 | 4.5 · 4.18 |
| 예약어(enum 값·상태값·함수·행동 이름)를 id·변수 이름·루틴 `label`·트리거 `id`로 씀 / 변수 이름에 `.` | 오류 | 4.5 |
| 상태값을 쓸 수 없는 대상에 씀 (필의 `.node`, NPC의 `.active`, 이벤트의 `.talking`) | 오류 | 4.5 · ET5-2 · ET5-3 |
| id와 같은 이름의 변수 | 오류 | 4.5 |
| `target ==` 비교 id 종류가 `target` 칸 종류와 다름 | 경고 | 4.5 |
| 조건식의 실패 코드가 목록에 없음 | 오류 | 4.9 |
| `set` 값 타입 불일치 / NPC `set`이 `mem`을 씀 / NPC `use`의 `mem` 효과 | 오류 | 4.18 · IA6 |
| NPC `set`이 남의 스탯·남에게서 나가는 관계를 바꿈 | 오류 | RS2 |
| 스탯 이름이 상태값과 겹침 | 오류 | 4.17 |
| `phil_wake`: 없는 `end.` 값 / `reset`과 다른 항목이 섞임 | 오류 | 4.17 |
| `phil_cap`이 `default`보다 작거나 `max`보다 큼 | 오류 | GR9 |
| `~N`을 `combat`·`skill`·`body` 그룹에 씀 | 경고 | GR9 |

**D3. 루틴 시트 (`npc_{nnn}` · `event_{nnn}`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 가리키는 `label` 없음 / 파일 안 `label` 중복 | 오류 | 4.6 |
| 아무도 가리키지 않는 `label` | 경고 | 4.6 |
| 0분 고리 | 경고 | 4.8 |
| `target`·`param` 종류 불일치 / 금지된 시간 컬럼 / `time_required`인데 시간 없음 / `talk`·`overhear` = `required`인데 칸이 빔 | 오류 | 4.11 |
| `talk_id`·`overhear_id`·`journal` 사용 불가 행동에 씀 / 흐름 노드에 `journal` | 오류 | NC4 · JN6 |
| `stay`에 노드 `anim`도 spot 기본 동작도 없음 | 경고 | 4.14 |
| `user` = `npc` 행동을 이벤트 시트에 씀 / NPC 시트에 `actor` / 이벤트의 `interrupt`·`command`·`bark`에 `actor` 없음 | 오류 | ET4 · ET4-1 · ET4-2 |
| `actor`가 그 이벤트의 `gather` 대상에 없음 | 오류 | ET4-5 |
| `actor`가 대화 화자에 없음 | 경고 | ET4-6 |
| 캐릭터만 받는 대상에 이벤트 id (`talk ceremony`) / `join` 대상이 캐릭터·이벤트 표에 없음 | 오류 | ET2-2 · ET2-3 |
| 이벤트 시트의 `actor` 없는 `lock`·`unlock`·`seal` (세계 차원 잠금) | 경고 | ET6-3 |
| 공동 구간 밖 `talk`의 상대 시트에 짝 `join`이 없음 | 오류 | GT5 |
| 열리지 않은 구간(`gather` 실패 갈래)의 `release` | 경고 | GD4 |
| `seal`된 장소를 여는 `unlock`·`end`·열쇠 소지자가 없음 / `locked`로 시작하는 가게에 여는 루틴이 없음 | 경고 | DL2 · 3.1 |
| `sleep`의 `spot`이 비었거나 `bed_`가 아님 / `{self.bed}`인데 `bed`가 빔 | 오류 | BD6 |
| 같은 `home`·같은 `bed`를 쓰는 사람이 둘 | 경고 | BD6 |
| 루틴·트리거가 `persist` 보관함을 씀 | 오류 | PB8 · PB12 |

**D4. 처리 구간·트리거 (`npc_{nnn}_trg` · `event_{nnn}_trg`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 행 순서로 `on_` 구간에 흘러듦 (빈 `next`, 조건이 있으면 빈 `else`도) / 첫 `on_` label 아래에 `on_`이 아닌 label | 오류 | TR2-3 · TR10 |
| 실패할 수 있는 행동(`action.csv` `fail_pre`·`fail_run` · `start` · `duration`+`end`)의 빈 `fail`로만 `on_` 구간에 흘러들 수 있음 | 경고 | TR2-3 |
| 트리거 `id` 중복 / `cond` 빈 칸·식 오류 | 오류 | TR3 |
| `jump`·`call`인데 `label` 없음·루틴에 없음·`on_`으로 시작 안 함 | 오류 | TR2-4 · TR3 |
| `jump` 구간에 `return` | 오류 | TR2-5 · TR4-2 |
| `call` 구간에 `return` 없음 / 처리 구간 안에서 `end` — 처리 구간의 범위 = `on_` label에서 `next`·`else`·`fail`을 따라 **실제로 갈 수 있는 행** (본 루틴 영역으로 나가면 끝 · `goto on_공통몸통`의 `return`도 셈) | 경고 | TR2-5 · TR10 |
| `bark`인데 `param` 없음 또는 `label` 있음 / NPC 트리거에 `actor` / 이벤트 `bark`에 `actor` 없음 | 오류 | TR3 |
| `bark`에 `force` / 같은 `priority`·같은 조건의 트리거 | 경고 | TR3 |

**D5. 묶음 (`tpl`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 묶음 이름 중복 / `tpl`로 부른 묶음이 없음 / 순환 | 오류 | TP6 · 4.16 |
| 본문 `{x}`가 `params`에 없음 / `tpl` 행에서 값 누락·없는 이름 | 오류 | 4.16 |
| `_after`를 쓴 묶음이 루틴 마지막 행에서 펼쳐짐 / 루틴 시트에 `_after` | 오류 | TP9 |
| 묶음 안 `on_` label / 펼친 뒤 `user` 불일치 | 오류 | 4.16 |
| 행이 없는 묶음 | 경고 | 4.16 |
| 펼친 결과 | 보고 | TP7 |

**D6. 장소·spot·연결**
| 검사 | 결과 | 근거 |
|---|---|---|
| Godot 도구 목록에 장소 노드가 없음 | 오류 | SC3 |
| 루틴·`container.csv`·`item_init.csv`·`bed`의 spot이 `spot.csv`에 없음 / `spot.csv` 중복·없는 장소 / 캐릭터 행동에 `i_` spot·아이템 행동에 캐릭터 spot | 오류 | SP15 · SP8-7 |
| (Godot 단계) Marker3D 목록 ≠ `spot.csv` / `Spots`에 `i_`·`ItemSpots`에 `i_` 아닌 이름 | 오류 | SP15 |
| `door_…`: 그 장소에 없는 문 이름 / 너머가 같은 문이 둘인데 장소 id로 부름 / 문 이름이 그 장소의 다른 spot과 겹침 | 오류 | SP17-5 |
| `spot.csv`에 있는데 아무도 참조하지 않음 | 참고 | SP15 |
| 연결이 `parent` 구조와 맞지 않음 / 연결 없는·고립된 장소 | 오류 | 3.2 |
| `fixed`와 `auto` 차이가 `link_warn_pct`%·`link_warn_minutes`분 이상 | 경고 | 3.2 |
| `auto` 변화 + 그 구간을 지나는 빠듯한 노드 / 이동속도로 시간이 달라지는 경우 | 보고 | 3.2 · MV |
| 잠긴 장소가 `npc`의 `home`인데 그 사람에게 그 열쇠가 없음 | 오류 | KY6 |
| 열린 통로(`opening`)가 있는 장소가 `locked`·`sealed`로 시작 / `lock` 대상 | 경고 | RM8 |

**D7. 스탯·관계·변수**
| 검사 | 결과 | 근거 |
|---|---|---|
| `tie` 짝이 맞지 않음 (`to` = `phil` 제외) / `from`에 `phil` | 오류 | TI3 · RS6 |
| 아무도 쓰지 않는·읽지 않는 변수 | 경고 | 4.18 |
| 변수·스탯·관계별 쓰는 곳·읽는 곳 / 루틴의 `ever_…`·`ends()`·`end.` 사용 | 보고 | 4.18 · LP6 |

**D8. 아이템·보관함·상점**
| 검사 | 결과 | 근거 |
|---|---|---|
| `key`인데 `key_for` 빔 / `bonus`에 `body`·`asset` 스탯 | 오류 | 5.4 |
| `equip`인데 `slot` = `none` | 경고 | 5.4 |
| 상점 id 접두어 뒤 장소 이름 ≠ `place` | 오류 | SH3 |
| `item_init`: 없는 id·슬롯 겹침·`count` < 1·`slot` = `none` 장착 | 오류 | IN3 · IN7 |
| 잠긴 장소·보관함인데 열쇠·주인·`lock_level`·`unlock_cond` 모두 없음 | 경고 | IN7 · BX12 |
| 보관함 id가 `box_{place}_{spot}` 규칙과 다름 / 한 spot에 보관함 둘 / 없는 장소·`i_` 아닌 spot | 오류 | BX4 · BX12 |
| `persist`인데 `capacity` 빔 / `unlock_cond`와 열쇠·`lock_level`이 함께 있음 | 오류 | PB2 · PB5 · PB12 |
| `persist` 보관함 목록 | 보고 | PB12 |
| 장착 아이템 3D 모델 없음 | 경고 | EQ7 |

**D9. 플레이어 행동·루프·엔딩**
| 검사 | 결과 | 근거 |
|---|---|---|
| `ends_loop`: `interact` + `died` / `situation` + `suicide` / 스스로 죽음에 `locked` 값이 있음 | 오류 | SD1 · SD3 |
| `{target}_…` bark가 없음 | 경고 | PA8 |
| `until`과 `minutes`가 둘 다 있음 / `cond`가 `until` 뒤에도 참일 수 있음 (지난 시각에 시작) | 경고 | PA5 |
| `strike`에 `until` | 오류 | PA5 |
| 행동별 목격 처리 방식 · `saw()`를 쓰는 트리거 | 보고 | WT12 |
| 엔딩 조건 식 오류·정의 안 된 변수 | 오류 | ED8 |
| 도달할 수 없어 보이는 엔딩 (쓰는 변수를 아무도 `set`하지 않음) | 경고 | ED8 |
| 엔딩 목록·조건이 쓰는 변수 | 보고 | ED8 |

**D10. 대사 시트 (`dlg_{nnn}`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 대화 id 번호 ≠ 시트 번호 / 대화가 두 시트에 걸침 / 같은 인물 조각 시트끼리 대화 id 중복 | 오류 | ID3 · DS1 · DS2 |
| 모르는 `ctl` 기호·없는 도착점·닫히지 않은 묶음 / 3단계 이상 | 오류 | 7.7 |
| 거절 bark `bk{nnn}_busy` 없음 (`npc`·`animal` — ID5 적용 범위) | 오류 | PT1 |
| 내장 반응 bark(`hit`·`woken`·`caught`·`saw`·`sleeper`)가 ID5 적용 범위만큼 없음 | 경고 | ID5 |
| 이벤트 대사 첫 줄 `speaker` 빔 | 오류 | DE3 |
| 빈 `?`(그 외)가 없는 `?` 묶음 | 경고 | DC9 |
| `--` 빠짐 의심 패턴 / `->` 남용 / 행 순서가 크게 바뀜 | 경고 | 7.7 |
| `ov` 경로별 퍼센트가 줄어듦 / 경로 수 과다 / 말풍선이 `bubble_min_sec`초 미만 | 경고 | DC3 · DC4 · TS6 |
| 경로별 1초당 글자 수 / 경로 시간 변화 / 대화를 나무 모양으로 펼친 미리보기 / 전체 대화 목록 | 보고 | DC4 · DT4 · DE4 · 7.8 |
| `locked`가 선택지(`*`·`**`)가 아닌 줄에 있음 | 오류 | CH3 |
| `chose()`·`ever_chose()`의 대화가 없거나 그 대화에 그 이름의 선택지(`*이름`)가 없음 | 오류 | 7.7 |
| `effect` 한 항목이 `대상 = 값`·`대상 +값`·`대상 -값` 모양이 아님 / `locked` 한 항목에 `?`가 둘 이상 | 오류 | PA2 · CH2 |
| 회색만 남을 수 있는 메뉴 (회색 조건이 있고, 빈 `*`도 `cond`·`locked` 없는 선택지도 없음 — 모두 숨김은 건너뜀이라 정상) | 경고 | CH4 |
| `voice` id 중복 (대사 시트·`cutscene.csv` 전체) | 오류 | 7.8 |
| `voice`가 빈 줄 목록 = 녹음 대본 / `voice` id는 있는데 파일 없음 | 보고 | 7.8 |

**D11. 레일 (`rail.csv`)**
> 파이썬은 구조·참조·값 모양을 검사하고, 아래 표의 루틴 시각·NPC 위치 대조(RL11·RL12-5·`gate` 노드 시각)는 봇 시험이 실제로 돌려 확인한다 (RL14, 2026-12-18)

| 검사 | 결과 | 근거 |
|---|---|---|
| `start`·`cancel`이 첫 행이 아닌 곳에 있음 / 첫 행에 `start`가 없음 / 같은 `rail`의 행이 떨어져 있음 / `step`이 1부터 이어지지 않음 | 오류 | RL1 · RL2 |
| `places`·`route_to`·`barks`의 장소 id, `late_act`의 행동 id, `strike`·`only`·`gate`의 인물 id가 없음 / `only` 값이 목록 밖 | 오류 | RL4~RL7 · FO1 · RL5-1 |
| `late`가 `execute`인데 `late_act`가 `situation` 행동이 아님 / `execute`가 아닌데 `late_act`가 참 / `hurry`인데 `route_to`가 빔 | 오류 | RL5 |
| `go` = `auto`인데 `route_to`가 빔 / `late`가 `none`이 아님 / 자동 이동 도착 예정이 `deadline`·다음 구간 `gate` 노드 시각보다 늦음 | 오류 | RL4-1 |
| 레일 단계(`start`에 `mem.rail_stage`)의 이동 구간(`goal` = `phil.place == …`)이 `go` = `free`인데 `gate`도 `late` = `execute`도 없음 (일부러 남긴 곳은 `_note`에 이유) | 경고 | 6.6 "이동 자유 없음" |
| `gate`를 채운 구간의 `late`가 `none`·`hurry`가 아님 | 오류 | RL5-2 |
| `goal`이 `talked(tk…)`인데 `gate`·`go` = `auto` + `route_to` 인물·`only` = `talk:` 가 모두 없음 (필이 가만히 있으면 막힘) | 오류 | RL5-2 |
| `goal`에 `talked(mo…)` (필의 혼잣말 — 띄우는 곳이 없어 막힘) / `deadline`이 빈 구간의 `goal`을 이루는 길이 없음 (RL13 안전장치 밖) | 오류 | RL5-2 · RL13 |
| `only` = `talk:인물` 구간의 `goal` 대화가 그 시각 그 인물 노드의 `talk_id`가 아님 (집중 모드 중엔 노드가 안 넘어가 말 걸기로 안 나옴 → `go` = `auto` + `route_to` 인물로) / 구간 `from`이 그 인물이 구간 장소에 도착하는 분과 같음 | 오류 / 경고 | FO3 · GC4 · TR13-2 |
| `only`의 `act:` 행동이 `player_action.csv`에 없음 | 오류 | FO1 |
| `gate`의 label이 그 인물 루틴(펼친 `tpl` 포함)·처리 구간에 없음 | 오류 (루틴 시트가 아직 없으면 **보고** = 미작성 목록) | RL5-1 · RL14-1 |
| `gate` 노드의 `cond`에 단계 조건이 있는데 이 구간의 단계가 빠짐 / 노드 시각이 앞 구간 시작 ~ 이 구간 `deadline` 밖 | 오류 | RL12-1 · RL14-1 |
| `places`·`route_to`가 모두 비어 있고 `only`도 빔 (지금 장소에 묶임) | 경고 | RL4 |
| `wait_until`이 있는 구간의 `places`에 `seat_` spot이 하나도 없음 (기다리기를 할 수 없음) | 오류 | RL6 · TS4 |
| 마지막 구간에 `effect`가 없음 (레일이 끝나도 아무것도 안 바뀜 → 다음 날 같은 레일) | 경고 | RL2 |
| `start`에 `mem.free_play`가 든 레일에 `cancel`이 없음 / `late`가 `none`이 아닌 구간 | 경고 | RL10 |
| `gate` 노드 시각에 그 NPC의 루틴 장소가 구간 장소(`places`·`route_to`) 밖 / 구간 `deadline`이 그 노드의 끝·`!시각`과 같은 분 | 경고 | RL11 |
| `gate` 노드 시작이 필의 자동 도착 예정과 같은 분이거나 앞섬 / 자동 이동 목적지가 그 시각에 잠긴 건물 (여는 NPC 루틴이 없거나 늦음) | 경고 | RL11-1 · RL11-2 |
| 단계 조건 없는 `command`·`escort`(대상 `phil`)가 레일 단계 중 실행될 수 있는데 목적지가 그 시각 레일 구간 장소 밖 (`mem.free_play` 조건도 없음) | 경고 | RL12-5 |
| 레일별 구간 목록·시각표 / 단계별로 쓰는 대화·bark id / **단계별 기준표** (구간·시각·갈 곳·늦음·`gate`·각 NPC 위치) / 아직 없는 `gate` label 목록 | 보고 | 6.6 · RL14-2 |
| 같은 레일 안 `label` 중복 (레일 `label`은 루틴 label이 아니라 예약어 검사는 안 함) | 오류 | RL2 |
| 봇 시험 (Godot `test_rail` — `ideal`·`idle`·`wander`·`chaos`) — `idle`로 끝까지 못 감 / RL13 막힘 / 단계 변수가 오르지 않음 | 오류 (시험 실패) | RL14-3 |

**D12. 컷신 (`cutscene.csv`)**
| 검사 | 결과 | 근거 |
|---|---|---|
| 쓰는 곳(`ending.csv` `cutscene`·`opening`·`end_radio`·차 컷신)의 컷신 id가 `cutscene.csv`에 없음 / 없는 그림 / 컷신 첫 줄 `speaker` 빔 / `?` 묶음이 컷신 안에서 닫히지 않음 / 선택지(`*`) 줄 | 오류 | CS1 · CS2 · CS4 · CS6 |
| `speaker`의 `narr` 외 인물이 `character.csv`에 없음 | 오류 | CS7 |
| 컷신 목록·그림 목록 | 보고 | CS6 |

---

## 부록 E. 결정 이력·번호 대응표

**E1. 규칙 접두어 목록** — 부록 항목 번호 D1~D12·E1~E3은 **부록의 항목 번호이고 규칙 번호가 아니다**. 접두어는 문서 전체에서 하나의 묶음에만 쓴다. 묶음 안 항목은 `TR4-3`처럼 `-n`

| 접두어 | 내용 | 절 | | 접두어 | 내용 | 절 |
|---|---|---|---|---|---|---|
| CF | 조절 상수 | 1.5 | | PA | 플레이어 행동 테이블 | 5.1 |
| SN | 시트 이름 번호 | 1.6 | | CB | 전투 | 5.2 |
| SC · RM · VH | 장면 `scene` · 건물 안의 방 · 차 | 3 | | MV | 이동속도 단계 | 5.2 |
| KY | 열쇠 소지자 | 3.1 | | EQ | 장착 3D 표시 | 5.2 |
| DL | 교착 방지 | 3.1 | | TS | 시간 비율 | 5.3 |
| TL | 장소 연결 | 3.2 | | MO | 화폐 | 5.4 |
| FT · FA · FD | 실패 규칙: 시간 · 행동 · 대화 | 4.8 | | SH | 상점 | 5.4 |
| GB · GC · GD | 공동 구간: 시작 · 진행 중 · 끝 | 4.10 | | IN | 처음 소지품·배치 | 5.4 |
| ET | 이벤트 | 4.10 | | BX | 보관함 | 5.4 |
| GT | NPC끼리 인사·짧은 대화 | 4.10 | | PB | `persist` 보관함 | 5.4 |
| EX | 엑스트라 | 4.10 | | IA | NPC 아이템 행동 | 5.4 |
| TR | 트리거 | 4.12 | | PI | 필의 아이템 조작 | 5.4 |
| JN | 일지 | 4.13 | | XC · TD · ST | 교환 화면 · 거래 · 훔치기 | 5.4 |
| SP | spot (SP10~ 이름 규칙) | 4.14 | | WT | 목격자 판정 | 5.5 |
| NC | 노드 컬럼 규칙 | 4.15 | | LE · BD · SL · SD | 루프 끝 · 침대 · 잠 · 스스로 죽음 | 6.1 |
| | | | | RL · FO | 이탈 방지 레일 · 집중 모드 | 6.6 |
| TP | 묶음 `tpl` | 4.16 | | LP | 루프를 넘어 남는 것 | 6.2 |
| TI | 관계 종류 `tie` | 4.17 | | WK · CS | 루프 시작 연출 · 컷신 시트(`cutscene.csv`) | 6.3 |
| RS | 스탯·관계 규칙 | 4.17 | | SV · BM | 자동 저장 · 책갈피 | 6.4 |
| GR | 성장 밸런스 | 4.17 | | ED | 게임 엔딩 | 6.5 |
| OH | 엿듣기 들키기 | 7.2 | | DC | 대화 시간 주의 사항 | 7.3 |
| PT | 진행 중 말 걸기 | 7.6 | | ID · DS · DT · DE | 대화 id · 시트 나누기 · 시간 · 편의 기능 | 7.8 |
| CH | 선택지 숨김·회색 · 기억은 선택지를 더한다 | 7.7 | | | | |

**E2. 옛 번호 → 새 번호** (2026-12-01 정리. 예전 메모·대화의 번호를 읽을 때)

| 옛 규칙 번호 | 새 번호 | | 옛 절 | 새 절 |
|---|---|---|---|---|
| 3.1 K1~K5 / S1~S4 | KY1~KY5 / DL1~DL4 | | 4.12 체크리스트 | (삭제 → E3) |
| N1-1~3 / N2-1~6 / N3-1~6 | SC1~3 / SP10~SP15 / TI1~6 | | 4.13~4.19 | 4.12~4.18 |
| 4.8 T1~T4 / A1~A7 / D1 | FT1~4 / FA1~7 / FD1 (FD2 새로) | | 4.20 · 4.21 · 4.22 · 4.23 | 5.1 · 5.2 · 5.3 · 5.4 |
| 4.10 B1~6 / C1~6 / D1~2 | GB1~6 / GC1~6 / GD1~2 | | 4.28 | 5.5 |
| E1-1~E1-7 · E2 · E3 (표 안 ①~) | ET1~ET7 · ET8 · ET9 (ET1-1~) | | 4.24 · 4.25 · 4.26 · 4.27 · 4.29 | 6.1 · 6.2 · 6.3 · 6.4 · 6.5 |
| F1 ①~⑤ / F2 | GT1~5 / EX1 | | 5.1~5.6 | 7.1~7.6 |
| 4.13 T1~T13 (표 안 ①~) | TR1~TR13 (TR4-3 …) | | 5.7 | (삭제 → E3) |
| J1~J15 / P1~P9 (P8-1~) | JN1~15 / SP1~9 (SP8-1~) | | 5.8 · 5.9 | 7.7 · 7.8 |
| 4.16 ①~④ / 4.17 ①~⑧ | NC1~4 / TP1~8 | | 6장 미정 · 7장 다음 논의 | 8장 · (7장 삭제 → E3) |
| R1~R6 / V1~V7 / M1~M5 / SP(이동속도) | RS1~6 / EQ1~7 / MO1~5 / MV | | | |
| SH-ID1~3 · SH1~SH11 (SH3 결번) | SH1~3 · SH4~SH14 | | | |
| BX2-1 · BX2-2 · BX3~BX10 | BX3 · BX4 · BX5~BX12 | | | |
| EV1~EV10 (엿듣기 들키기) | OH1~OH10 | | | |
| 5.3 #1~#9 / 5.6 ①~⑥ / 5.9 E1~E6 | DC1~9 / PT1~6 / DE1~6 | | | |

**E3. 결정 이력** — 본문에는 현재 규칙만 두고, 바뀐 이름과 끝난 목록은 여기에

| 무엇 | 예전 | 지금 |
|---|---|---|
| 장소의 Godot 장면 컬럼 | `place_id` | `scene` (SC1~SC3) |
| 깨어 있는 채 끝난 루프 | `end.reason` = `timeout` | `stayed_up` (실패 코드 `timeout`과 헷갈려서) |
| 처음 소지품 테이블 | `npc_equip.csv` | `item_init.csv` (5.4 IN) |
| 루프를 넘는 아이템 | 아이템별 `keep` 컬럼 · 해금 메뉴 | `persist` 보관함 (5.4 PB) |
| 노드의 대화 칸 | `dialogue_id` 하나 | `talk_id` / `overhear_id` (7.1) |
| 대화 분기 | 블록 이름 + `cond` + `next` | `ctl`의 `?` 조건 묶음 (7.7). 맞는 갈래가 없으면 건너뜀 (DC9) |
| 작성용 묶음을 부르는 행 | `use` | `tpl` (아이템 사용 행동 `use`와 충돌해서, 4.16) |
| 스스로 죽음 | "오늘 포기" 메뉴 | 원형 메뉴의 `suicide` 행동 (6.1 SD) |
| 보관함 주인 | 규칙 없음 | 자동 열쇠 → **폐지** (2026-12-02): 주인도 열쇠 아이템 필요 (KY4 · BX5) |
| 장소 주인·사는 사람의 열쇠 | 자동 열쇠 (`owner`·`home`) | **폐지** — 잠긴 곳은 누구나 열쇠 아이템 (KY4·KY5), `owner` = 주인 표시만 (2026-12-02) |
| 주인집 | `house_owner` 건물 + 앞·방 | 숙소 안의 방 `lodg_owner`(숙소 주인방, 문 열림) (2026-12-02) |
| 유치장 · 종탑 id | `holding_cell` · `bell_tower` | `police_station_cell` · `church_tower` (방 이름 규칙 RM2, 2026-12-01) |
| 장소 구조 | 건물 = 공간 하나 | 건물 id = 입구 공간 + 안쪽 방 (RM1~RM7), `home` = 자는 방 / 차 = `vehicle` 장소 (VH) |
| 야외 출입 | 야외는 테두리 어디로든 | 입구를 둔 야외 = 울타리, 입구로만 (RM11, 2026-12-03) |
| 마을 밖 출구 | 프랭크가 도로 봉쇄 | 06:00 전부터 바리케이드로 봉쇄 (지키는 사람 없음), 필은 운전 안 함 (VH6, 2026-12-05) |
| 4루프 자동 하루 종료 | 튜토리얼로 하루를 자동으로 끝냄 | 없음 (LE1) → 4루프 튜토리얼 = **잠 + 30:00 마감** (2026-12-05) |
| 세이브/로드 튜토리얼 | 5·6루프 세이브·로드 | **책갈피** 저장(5루프)·불러오기(6루프), 해금 = 5루프 필의 혼잣말 (BM12, 2026-12-05) → 단계 5 저장·불러오기 / 단계 6 다른 선택 (2026-12-06) |
| 초반 진행 | 루프 번호(1~6루프)로 셈, 자유도 제한 방식 미정 | **단계** `mem.rail_stage` 1~6 + `rail.csv` 레일 (6.6, 2026-12-06). 못 마치면 같은 단계 반복, 단계 6 끝 = `free_play`. 기상 혼잣말 조건도 `loop == 2` → `mem.rail_stage == 2` |
| 레일의 늦음 처리 | `late` = `command`·`escort` + `late_by` NPC — 마감이 지나면 레일이 NPC를 부림 | **레일은 필 쪽만** (`none`·`hurry`·`execute` + `late_act` — `approach`는 같은 날 `go` = `auto`로 대체, 아래 줄), 필을 이끄는 NPC 행동은 루틴의 **단계 노드** (RL12) + 레일 `gate` 칸은 검사용 (2026-12-14). 이유: 레일이 루틴 밖에서 NPC를 끼워 넣어 하루가 밀리고, 마감 뒤에만 작동해 NPC가 먼저 거는 장면을 못 만들어 대화 목표 구간 13곳이 막혔음 |
| 레일 단계의 이동 | 필이 직접 걸어가고 마감에 `hurry` · `approach` | **`go` = `auto` 자동 이동** — 레일 단계는 이동 자유 없음 (스토리·튜토리얼 전달이 목적, 2026-12-14). 이유: 필이 늦게 오면 NPC 단계 노드가 `absent`로 빗나가 진행이 막힘 |
| 같은 분 강제 노드 겹침 | 규칙 없음 | **시트 번호 순**, 뒤쪽은 대화가 끝난 뒤 재판정 (RL12-6, 2026-12-15) |
| 같은 분 강제 노드 — 앞 노드를 수락함 | 정하지 않음 (데려가는 사람이 둘이 될 수 있음) | 앞 `escort`·`command`를 수락했으면 뒤쪽은 FA3 실패, 거절했을 때만 이어짐 (RL12-6, 2026-12-15) |
| 필의 문 잠그기 | 행동 없음 (지나가기만 하면 문 상태 유지) | `lock_door`·`unlock_door` + 조건 함수 `key()` (KY7, 2026-12-15) |
| 잠 상한 | `sleep_max_minutes` 600 | 720 — 단계 4 잠 튜토리얼에서 깬 시각(18:28쯤) → 30:00(약 692분)을 한 번에 (2026-12-06 · 2026-12-15 깨는 시각 바로잡음) |
| 자살 방법 | 절벽·권총·약 | + 종탑 `jump_tower` · 욕조 토스터 `toaster_bath` (차에 뛰어들기 대신), 라디오 부수기 `radio_smash` (`loop >= 10`) (2026-12-05) |
| spot 목록 | Godot 장면의 Marker3D가 원본 | `csv_edited/spot.csv`가 원본, 위치만 배치·장면 (SP2·SP16, 2026-12-03). `character.csv`의 `bed` 채움 |
| 공통 실패 | `move`의 `locked`, `talk`의 `dlg_*`를 `action.csv`에 적음 | FT·FD·FA1(이동)은 공통 → CSV에 적지 않음 (4.11) |
| plan.md ↔ CSV 차이 (부록 A) | plan.md의 예전 인물·숙소 설정 16항목 | plan.md 2장에 반영 (2026-12-01), 얼음 조각 선생님 = 데비 (plan.md 8.4) — 부록 A 끝 (2026-12-08) |
| 추가가 필요한 인물 (부록 B) | 술집 상점의 판매자가 없음 | 거스 `gus` + 사무엘·올리브·에이미 (2026-12-01) — 부록 B 끝 |
| `player_action` 회색 표시 | `show_locked` (bool) | `locked` 조건식 `조건 ? bark` 나열 (5.1, 2026-12-11) → 대사 선택지도 같은 칸 (7.7 CH, 2026-12-12) |
| 프랭크·루시 그날 변수 | `frank_lucy_done` | `frank_lucy_today` (기억과 짝인 그날 변수는 `_today`, 2026-12-11) |
| 이야기에서 채울 것 (부록 C) | 금고 단서·내용물·라디오·책갈피 튜토리얼·엔딩 | plan.md 10장·단계 5 (2026-12-05~08). 남은 초반 레일 대사는 system.md 8장(남은 일)으로 — 부록 C 끝 |

- **끝난 논의 목록** (옛 4.12 · 5.7 · 7장): 노드 컬럼 구조 · `action.csv` 값 검토 · 노드별 끊김 설정 · 진행 중 말 걸기 · NPC 상태값 · 모든 노드에 `cond` · 같은 분 처리 순서 · 루틴 안 재사용(묶음) · 트리거 정책 · 변수 테이블 · 플레이어 개입·전투 · 시간 비율 · 대사 흐름 표기·대사 시트 · 장소 연결 · 기억·일지 · 아이템 시스템 · 세이브·책갈피 · 목격자 판정 · 성장 밸런스 · 엿듣기 들키기 · 게임 엔딩 · 루프 시스템(끝·남는 것·보관함·시작 연출) → 모두 본문에 반영됨
- **2026-12-01 검수 반영**: 규칙 번호 전체 정리(E1·E2) · 장 재배치(5장 플레이어·아이템, 6장 루프, 7장 대화) · 문서에서 CSV 값 중복 제거(스탯 표·`stat_mod` 값·행동 목록) · 부록 D 검사 목록 · `md/cheatsheet.md` 작성 요약
