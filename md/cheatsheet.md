# 작성 치트시트 — NPC 루틴·트리거·대사 시트

> `md/system.md`의 요약. 규칙이 다르면 **system.md가 기준**. 괄호 안은 system.md의 규칙 번호.
> 아래 예시는 모두 **설명용(가상 예)**.

---

## 1. 시트·이름 규칙

| 무엇 | 이름 | 예 |
|---|---|---|
| NPC 루틴 / 트리거 | `npc_{nnn}` / `npc_{nnn}_trg` (번호 세 자리 = `character.csv` `sheet_num`) | `npc_015`, `npc_015_trg` |
| 이벤트 루틴 / 트리거 | `event_{nnn}` / `event_{nnn}_trg` | `event_001` |
| 대사 시트 (조각은 뒤에 이름) | NPC `dlg_{nnn}` / 이벤트 `dlg_e{nnn}` | `dlg_015`, `dlg_015_work` |
| 대화 id | `{종류}{nnn}_{이름}` — `tk` 필과 대화 · `ov` NPC끼리 · `mo` 혼잣말 · `bk` 한두 마디 (이벤트는 `tke001_…`) | `tk015_work`, `bk015_busy` |
| 처리 구간 label | `on_` 으로 시작, 본 루틴의 마지막 `end` 아래 (TR2) | `on_help_ned` |
| 예약어 금지 | 루틴 `label`·트리거 `id`·변수·id에 실패 코드·enum 값·행동 이름을 쓰지 않음 (`late`·`lost`·`refused`·`cancelled` 등 → `p_late`·`b_lost`, 4.5) | `called_off` |
| spot | 장소 이름 없이 snake_case. 예약: `entry` · `i_entry` · `i_…`(아이템) · `bed_…` · `seat_…` · `door_…`(문 앞, SP17) (SP10~SP17). 새 spot은 `csv_edited/spot.csv`에 먼저 (`entry`·`i_entry`·`door_…`는 안 적음 — `door_{너머 장소 id 또는 문 name}`은 문 목록에서 자동, 안팎은 spot이 속한 장소) | `counter`, `bed_1` |
| 보관함 / 상점 | `box_{장소}_{spot에서 i_ 뺀 이름}` / `shop_{장소}` | `box_police_station_desk` |
| 묶음 | `tpl` 시트에 묶음 이름, 루틴에서 `tpl` 행으로 부름 (4.16). 묶음 안 `_after` = 묶음 바로 다음 행 (TP9) | `tpl breakfast work=restaurant` |

- 필(`phil`)은 루틴 시트가 없음 — `dlg_001`만 (ET1-3)
- 숫자로 조절할 값은 `config.csv` 상수로 → 조건식에서 `cfg.이름` (CF2)
- 초반 단계 1~6: **레일**(`rail.csv`, 6.6) = 필 쪽 제한만 (갈 곳·숨김·마감·`execute`). **레일 단계는 이동 자유 없음** — 이동 구간은 `go` = `auto`로 필이 자동으로 걸어가 **NPC 장면보다 먼저 도착** → 루틴에 "필을 기다리는 행"을 넣지 않음 (RL4-1). **루틴은 매일 같은 시각·장소**로 쓰고, 단계별 대사 차이는 대화 안의 `?` 분기(`mem.rail_stage == 3` 등)로 / **집중 모드는 로직 시간도 멈춤** → NPC 노드가 안 넘어가 다음 대화는 레일이 `go` = `auto` + `route_to` 인물로 직접 시작 (FO3) · 필의 혼잣말(`mo`)은 레일 `goal`로 쓰지 않음 (RL5-2)
- **단계 노드** (RL12): 필을 이끄는 NPC 행동(`command`·`escort`·`interrupt`)은 루틴에 — 레일 단계에서만 강제할 것은 `cond`에 단계 조건(`mem.rail_stage <= 2` · `!mem.free_play`), `command`·`escort`는 묶음 한 줄 `tpl stage_force` (값 `act`·`place`·`talk`·`end`·`quit`, 자유 = 같은 대사만). 자유에도 필요하면 단계 조건 없는 강제 노드 가능 (레일 구간 밖으로는 이끌지 않음) · 같은 분에 여럿이면 시트 번호 순 · 앞을 수락하면 뒤는 실패 (RL12-6)
- **레일은 루틴에 맞춤** (RL11): 루틴을 짤 때 `rail.csv`의 `gate` 칸에서 그 인물을 찾아 그 label을 만듦 (목록 = plan.md 7장 "단계 노드 목록") — 그 시각 그 NPC가 루틴대로 구간 장소에 있어야 함 (마감은 노드 끝·`!시각`과 다른 분). 순서 = system.md 6.6 "루틴 작업 순서"

---

## 2. 루틴 시트 컬럼 (19개, 4.15)

| 컬럼 | 한 줄 설명 |
|---|---|
| `label` | 점프 도착점에만. 처리 구간은 `on_…` |
| `cond` | 실행 조건. 비우면 참, 거짓이면 건너뜀(`else`) — `wait_until`만 "기다리는 조건" |
| `start` | `HH:MM`까지 기다렸다 시작 (늦으면 `late`) / `!HH:MM` = 그 시각에 지금 노드를 끊고 시작 |
| `duration` | 분 |
| `end` | `duration`이 있으면 **마감**(넘으면 `overtime`), 없으면 **끝나는 시각** |
| `action` | 행동 이름 (`action.csv`) |
| `actor` | **이벤트 시트 전용** — 수행자 |
| `target` / `param` | 대상 / 추가 값 (행동마다 종류가 다름 — `action.csv`의 `target`·`param`) |
| `talk_id` / `overhear_id` | 필이 말을 걸 때 대화 / 필이 엿들을 때 대화 |
| `next` / `else` / `fail` | 성공 / `cond` 거짓 / 실패 때 갈 label. 비우면 다음 행 |
| `interruptible` | 비우면 `action.csv` 기본값. `FALSE` = 트리거가 못 끊음 |
| `spot` / `anim` | 장소 안 위치 / 동작 (연출만) |
| `journal` | 필이 같은 장소에서 봤을 때 일지에 남는 문장 (필의 시점) |
| `_note` | 메모 |

**시간 감각**
- 시각이 빈 노드 = 앞 노드가 끝나자마자 → 지연이 자동으로 뒤로 밀림 (4.2)
- **다른 NPC가 바꾼 것은 1분 뒤에 보임** — 23:00에 문을 여는 NPC가 있으면 들어갈 NPC는 23:01 이후로 (TR13)
- 이동 시간은 `place_link`에서 자동 → 루틴에 적지 않음

---

## 3. 자주 쓰는 패턴

**출근 → 근무 → 퇴근** (가게 주인)
```
label | start  | duration | action | target     | param           | spot    | journal
      | 06:30  |          | tpl    | breakfast  | work=restaurant |         |
      |        |          | unlock | restaurant |                 |         |
work  |        | 240      | stay   |            |                 | counter | 식당에서 일하는 루시를 봤다
      | !22:00 |          | lock   | restaurant |                 |         |
      |        |          | tpl    | go_home    |                 |         |      ← 집에 가서 잠 + end
```

**함께 하는 일 — 주관자 `gather` / 참여자 `join`** (4.10)
```
주관자 (마리아)                          참여자 (토미)
gather  | bruce|tommy? | end 07:35         move | piano_acad       
stay    | 30                              join | maria | end 07:40
release |                                 (다음 행 = 해산 뒤 할 일)
```
- `?` = 없어도 시작하는 선택 참여자. 필수 참여자가 없으면 주관자 `absent`
- 참여자는 **자기 `move`로 먼저 와서** `join` (자동 이동 없음, GB1)
- **모이기 실패**: `gather`가 실패하면(`absent` 등) 기다리던 참여자는 바로 `join`의 `fail` = `cancelled` (GD3) → 참여자 시트에 실패 갈래를 둠 · 그 갈래의 `release`는 아무 일도 안 함(GD4, 쓰지 않음) · 모이기 전 자리를 뜨면 "그 자리에 없음" (GB7)

**NPC끼리 짧은 대화** — 공동 구간 밖 `talk` = 상대 시트에 `join` **필수** (GT3·GT5)
```
마리아: talk | bruce | duration 5 | end 07:50 | overhear_id ov016_bruce_early
브루스: move | piano_acad_front → join | maria | end 07:55
```

**트리거 → 처리 구간** (4.12)
```
npc_015_trg
id       | cond            | mode | label       | priority | repeat
help_ned | ned_knocked_out | call | on_help_ned | 50       | once

npc_015 (본 루틴 맨 아래)
on_help_ned | seek   | ned |
            | stay   |     | duration 15
            | return |     |              ← call은 return으로 끊긴 노드에 돌아감
```
- `jump` = 돌아오지 않음 (구간 안에서 `goto`로 본 루틴에 연결) / `bark` = 끊지 않고 한마디만
- 우선순위: `bark` 0~9 · 작은 반응 10~49 · 큰 사건 50~89 · 응급(`force`) 90~100

**실패 분기** — 필이 먼저 가져가면 `no_item` (IA3)
```
label  | action | param        | fail
       | take   | baseball_bat | no_bat
       | equip  | baseball_bat |
no_bat | move   | bar          |            ← 맨손으로 술집에
```

---

## 4. 조건식 빠른 표 (4.5)

| 쓰는 것 | 예 |
|---|---|
| 변수 / 기억 | `ned_knocked_out` / `mem.nancy_school` |
| 스탯 / 관계 / 관계 종류 | `bruce.anger >= 70` / `rel(rita, phil, love) >= 50` / `tie(maria, tommy) == parent` |
| 시각 / 루프 횟수 | `time >= 08:30` / `loop >= 3` |
| 상태 | `rita.place == town_square` · `ned.node == work` · `self.fail == locked` · `restaurant.state == locked` · `ceremony.active` |
| 만남·거리 | `near(bruce, tommy)` · `met(a, b)` |
| 대화 | `talked(tk015_work)` · `chose(tk015_work, praise)` · `ever_talked(…)` — `talked`는 `->fail`로 끝나도 참 · 트리거로 끊기면 거짓 (노드는 `fail` 칸으로) |
| 필의 행동 | `acted(punch, ned)` (다음 1분만) · `saw(frank, punch)` · `gifted(poem_book, rita)` |
| 아이템·열쇠 | `has(ned, wallet)` · `has(phil, medicine, 3)` · `equipped(frank, police_vest)` · `key(phil, lodg_rm1)` (KY7) |
| 잠·전투·끝 | `asleep(ned)` · `fighting(phil)` · `end.reason == died` · `ends(suicide) >= 3` |
| 개수 | `count(mem.a, mem.b && near(b, phil)) >= cfg.loop_proof_min` |
| 상수 | `cfg.fight_min` (읽기만) |

- 바꾸기는 `set`: `target` = `self.anger`, `param` = `+10` (`+`·`-`면 변화량, 같은 분 합산). NPC는 **자기 스탯·자기에게서 나가는 관계만** (RS2), `mem` 금지

---

## 5. 대사 시트 (7.7·7.8)

**말투 기준**: 말높이·호칭 `character/_speech.md` · 인물 말투 `character/{id}.md` · 순서 `character/_guide.md` 4장 · 말줄임은 "……"

**컬럼**: `dlg, opt, ctl, cond, locked, speaker, text, sound, voice, face, anim, pct, time, mem, effect, journal, _note`
- `dlg`가 채워진 줄 = 대화 시작. `speaker` 비움 = 위와 같음, 선택지 줄은 필
- `mem` = 듣는 순간 얻는 기억 / `effect` = 대화가 끝날 때 적용 / `journal` = 그 줄을 지나면 일지
- `sound` = 그 줄부터 대사와 함께 깔리는 배경음 (비우면 계속 · `stop` = 끔) / `voice` = 더빙 id `{대화 id}_{nn}` (비우면 글자만 · 파일이 없어도 멈추지 않음) (7.8)
- **선택지 숨김·회색** (7.7 CH1~CH5): 스포일러가 될 것(지식 `mem`·사건 상황)은 `cond`로 **숨김**, 시도를 권할 것(능력·돈·도구)은 `locked`로 **회색** — `locked` = `조건 ? bark id`를 ` / `로 나열, 선택지 줄에만. `player_action`의 `cond`·`locked`도 같은 원칙
- **기억은 선택지를 더한다** (7.7 CH6~CH11 · 대사·루틴·트리거·상점을 만들 때 항상 점검): `mem`은 선택지를 **더하기만**(`!mem`으로 숨기거나 바꿔치기 금지) · **NPC는 매 루프 처음** — NPC `?` 갈래에 `mem` 금지(그날 일·고른 선택지만, 레일 상태 `mem.rail_stage`·`mem.free_play` 예외) · 필이 기억을 쓰는 말도 **선택지로**(혼잣말·속마음·bark는 예외) · NPC는 처음 듣는 반응 · `chose()`는 고르는 즉시 참(같은 대화 안 `!chose`·`count(chose)`·`->` 되돌아가기) · **CH11** 루틴·트리거·상점의 NPC 행동도 `mem` 금지(그날 고른 것·한 일로) · 필 행동을 저절로 일으키는 트리거 금지 (필 속마음 bark는 예외)

**`ctl` 기호**
| 기호 | 뜻 |
|---|---|
| (비움) | 대사 한 줄 |
| `*` / `*이름` | 선택지 (연달아 = 메뉴 하나). 이름은 `chose()`로 바깥에서 읽을 때만 |
| `**` | 선택지 안의 선택지 (최대 2단계) |
| `?` | 조건 묶음 — 위에서부터 처음 참인 것. 빈 `?` = 그 외 (없으면 경고, 맞는 게 없으면 건너뜀) · 모든 칸이 빈 `?` = 아무것도 안 함 (대사 아님) · `?` 안에 `?` 중첩 불가 |
| `--` | 가장 안쪽 묶음 닫기. **묶음 뒤에 공통 대사가 있으면 필수** |
| `=이름` / `->이름` | 점프 도착점 / 점프 |
| `->end` / `->back` / `->fail:코드` | 정상 끝 / 교환 화면으로 / 실패 끝 (노드 `fail`) |

**내장 반응 bark** (ID5): 인물마다 `bk{nnn}_busy`(거절) · `_hit` · `_woken` · `_caught` · `_saw` · `_sleeper` · `_noticed`(그래픽 노블 엿듣기를 알아챔 — `novel` 대화 참여자 12명) — 번호 = 반응한 사람

**컷신** (6.3 CS1~CS7): 모든 컷신은 `cutscene.csv` 한 시트 (`cut, pic, ctl, cond, speaker, text, sound, voice, _note`) · 첫 줄 `speaker` 필수 · 서술 줄은 `narr` · 그림 id `{컷신 id}_{nn}` · 선택지 없음 (`?` 분기만)

**`opt`** (시작 줄만, ` / `로 나열): `minutes=5` (`tk` 고정 시간) · `min=3` (`ov` 최소 시간) · `loop` (`mo` 반복) · `novel` (그래픽 노블 엿듣기 가능) · `secret=20` (엿듣기 들키기 난도 · 기준 0·20·40 · 1 이상이면 말풍선엔 「소곤소곤」만, 내용·기억은 그래픽 노블로만 = OH11)

---

## 6. 넘기기 전 점검

- [ ] `on_` 구간이 본 루틴의 마지막 `end` **아래**에 있고, 행 순서로 흘러 들어가지 않는가 (TR2-3)
- [ ] 첫 `on_` label **아래에 `on_`이 아닌 label이 없는가** (TR10) — 평소 생활로 돌아가는 줄기는 본 루틴 영역에, 처리 구간에 남을 몸통은 `on_` 이름
- [ ] `goto`·`branch`의 목적지는 **`next`·`else` 칸** (`target` 칸 아님)
- [ ] `call` 구간이 `return`으로 끝나는가 / `jump` 구간에 `return`이 없는가
- [ ] `python3 tools/convert/convert.py --check` 오류 0
- [ ] 공동 구간 밖 `talk`의 상대 시트에 `join`이 있는가 (GT5)
- [ ] 다른 NPC가 연 문·바꾼 변수를 **같은 분에** 읽고 있지 않은가 (TR13)
- [ ] 누가 `near()`·`.node`로 기다리는 상대가 있으면 **도착한 쪽·떠나는 쪽 모두 1분 이상 머무는가** (`stay` duration 1) — 바뀐 분에 바로 떠나면 기다리는 쪽이 못 봄 (TR13-2). `.node`를 보고 있으면 머무는 행에 새 label (예: 아서 `after_choke`)
- [ ] `wait_until`의 기다리는 조건은 **`cond` 칸** (`param` 아님 · NC1)
- [ ] `locked`로 시작하는 장소를 여는 `unlock`이 누군가의 루틴에 있는가 (3.1)
- [ ] `sleep`의 `spot`이 `bed_…`인가, `character.csv` `bed`가 채워졌는가 (BD6)
- [ ] `stay`에 `anim` 또는 spot 기본 동작이 있는가 (없으면 경고 · `default_anim` `idle`)
- [ ] 쓴 spot이 `spot.csv`에 있는가 (SP15) · `door_…`는 그 장소에 그 문이 있는가 (SP17)
- [ ] 대사의 `?`·`*` 묶음 뒤 공통 대사 앞에 `--`가 있는가
- [ ] 대화 id 번호 = 시트 번호인가 (`dlg_015`에는 `…015_…`만, ID3)
- [ ] 거절 bark `bk{nnn}_busy`와 내장 반응 bark(`_hit`·`_woken`·`_caught`·`_saw`·`_sleeper`)가 있는가 (PT1 · ID5 — `animal`은 `busy`·`hit`·`woken`만)
- [ ] 루틴 `label`·트리거 `id`가 예약어(실패 코드 등)와 겹치지 않는가 (4.5)
- [ ] 주관자 `gather`가 실패할 때 참여자 `join`의 `fail` 갈래가 있는가 (GD3)
- [ ] 조정할 숫자를 직접 쓰지 않고 `cfg.`로 썼는가
- [ ] `rail.csv` 구간의 시각·장소가 그 NPC 루틴과 맞는가 (예: 리타 07:00 광장, 낸시 06:35 낸시집앞 · 6.6)
