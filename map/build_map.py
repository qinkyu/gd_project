"""마을 배치 계산 — map/layout.json → 연결·이동 시간 · 검사 · town_map.svg/png · place_link 쓰기

사용법 (프로젝트 루트에서):
  python3 map/build_map.py            계산·검사 결과 보고 + 지도 그림 생성 (CSV는 그대로)
  python3 map/build_map.py --write    위 + csv_edited/place_link.csv에 씀

편집기(map/editor/serve.py)도 이 파일의 함수를 씀. 동선 규칙 W1~W7은 map/README.md.
실제 이동 시간은 나중에 Godot 도구가 계산함 (system.md 3.2) — 이 값은 그 전까지 쓰는 임시값.
"""
import csv
import heapq
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import deque

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP = os.path.join(ROOT, 'map')
DATA = os.path.join(ROOT, 'csv_edited')
LAYOUT = os.path.join(MAP, 'layout.json')
BACKUP = os.path.join(MAP, 'backup')
RES = 0.5  # 길찾기 격자 (m)
SIDES = ('N', 'E', 'S', 'W')
SPOT_NAME = re.compile(r'^[a-z][a-z0-9_]*$')


# ───────────────────────── 읽기 ─────────────────────────

def read_rows(path):
    """헤더 3행·주석 행을 뺀 데이터 행 (dict)"""
    with open(path, encoding='utf-8') as f:
        rows = list(csv.reader(f))
    head = rows[0]
    return [dict(zip(head, r)) for r in rows[3:] if r and not r[0].startswith('#')]


def read_places():
    """place.csv → (장소 dict, 구역 목록). 구역 = 주석 행 제목과 그 아래 장소 id 목록"""
    with open(os.path.join(DATA, 'place.csv'), encoding='utf-8') as f:
        rows = list(csv.reader(f))
    head = rows[0]
    places, groups = {}, []
    for r in rows[3:]:
        if not r:
            continue
        if r[0].startswith('#'):
            title = r[0].strip('#').strip().strip('─').strip()
            groups.append({'title': title, 'ids': []})
            continue
        d = dict(zip(head, r))
        places[d['id']] = d
        if not groups:
            groups.append({'title': '', 'ids': []})
        groups[-1]['ids'].append(d['id'])
    return places, groups


SPOT_CSV = os.path.join(DATA, 'spot.csv')
SPOT_IMPLICIT = ('entry', 'i_entry')  # 모든 장소에 있다고 봄 — spot.csv에 적지 않음 (SP2)
DOOR_PREFIX = 'door_'  # 문 앞 spot — 문에서 자동으로 생김, spot.csv에 적지 않음 (SP17)


def read_spots():
    """spot.csv → [{place, name, slots, anim, _note}] (system.md SP16)"""
    if not os.path.exists(SPOT_CSV):
        return []
    return read_rows(SPOT_CSV)


def _block_of(pid, places):
    try:
        return int(places[pid]['num']) // 100 * 100
    except (KeyError, ValueError):
        return 10 ** 6


def add_spots(new, places=None):
    """spot.csv에 새 spot 행 추가 — 장소의 묶음(#── 줄) 안, place.csv 순서 자리에. 이전 파일은 backup/
    new = [{'place', 'name'}]. 반환: 실제로 추가한 행 수"""
    if places is None:
        places, _ = read_places()
    with open(SPOT_CSV, encoding='utf-8') as f:
        lines = f.read().split('\n')
    while lines and lines[-1] == '':
        lines.pop()
    have = {tuple(r.split(',')[:2]) for r in lines[3:] if r and not r.startswith('#')}
    ncol = len(lines[0].split(','))
    titles = {}  # 묶음 번호 → place.csv 주석 줄 그대로
    with open(os.path.join(DATA, 'place.csv'), encoding='utf-8') as f:
        for r in csv.reader(f):
            if r and r[0].startswith('#'):
                m = re.search(r'(\d+)', r[0])
                if m:
                    titles[int(m.group(1))] = r[0]
    num = {pid: int(places[pid]['num'] or 0) for pid in places}
    added = 0
    for sp in new:
        pid, name = sp['place'], sp['name']
        if pid not in places or (pid, name) in have or name in SPOT_IMPLICIT or name.startswith(DOOR_PREFIX) or not SPOT_NAME.match(name):
            continue
        block = _block_of(pid, places)
        row = ','.join([pid, name] + [''] * (ncol - 2))
        # 같은 묶음의 주석 줄 찾기
        head = next((i for i, l in enumerate(lines) if l.startswith('#──') and re.search(rf'\b{block}\b', l)), None)
        if head is None:
            title = titles.get(block, f'#────────── {block}') + ',' * (ncol - 1)
            at = next((i for i, l in enumerate(lines) if l.startswith('#──')
                       and int(re.search(r'(\d+)', l).group(1)) > block), len(lines))
            lines[at:at] = [title, row]
        else:
            at = head + 1
            while at < len(lines) and not lines[at].startswith('#──'):
                p2 = lines[at].split(',')[0]
                if lines[at].startswith('#') or num.get(p2, 0) <= num[pid]:
                    at += 1
                else:
                    break
            lines.insert(at, row)
        have.add((pid, name))
        added += 1
    if added:
        os.makedirs(BACKUP, exist_ok=True)
        stamp = time.strftime('%Y%m%d_%H%M%S')
        shutil.copy(SPOT_CSV, os.path.join(BACKUP, f'spot_{stamp}.csv'))
        with open(SPOT_CSV, 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines) + '\n')
    return added


def m_per_min():
    cfg = {r['id']: r for r in read_rows(os.path.join(DATA, 'config.csv'))}
    return float(cfg['walk_speed']['value']) * float(cfg['sec_per_min']['value'])


def load_layout(path=LAYOUT):
    with open(path, encoding='utf-8') as f:
        return json.load(f)


# ───────────────────────── 격자 ─────────────────────────

class Grid:
    """0.5 m 격자. 칸마다 실내 장소 label / 야외 장소 label / 길 여부"""

    def __init__(self, layout, places):
        self.places = places
        rects = [p for p in layout['places'] if p['id'] in places] + layout.get('roads', [])
        if not rects:
            raise ValueError('그린 장소·길이 없음')
        self.x0 = math.floor((min(r['x'] for r in rects) - 2) / RES) * RES
        self.y0 = math.floor((min(r['y'] for r in rects) - 2) / RES) * RES
        x1 = max(r['x'] + r['w'] for r in rects) + 2
        y1 = max(r['y'] + r['h'] for r in rects) + 2
        self.nx = int(math.ceil((x1 - self.x0) / RES))
        self.ny = int(math.ceil((y1 - self.y0) / RES))
        n = self.nx * self.ny
        self.inner = [None] * n   # 실내(건물·방·차) label
        self.outer = [None] * n   # 야외 장소 label
        self.road = bytearray(n)
        self.rect = {p['id']: p for p in layout['places'] if p['id'] in places}

        def cells(r):
            i0 = int(round((r['x'] - self.x0) / RES))
            j0 = int(round((r['y'] - self.y0) / RES))
            i1 = int(round((r['x'] + r['w'] - self.x0) / RES))
            j1 = int(round((r['y'] + r['h'] - self.y0) / RES))
            for j in range(max(j0, 0), min(j1, self.ny)):
                for i in range(max(i0, 0), min(i1, self.nx)):
                    yield j * self.nx + i

        for r in layout.get('roads', []):
            for c in cells(r):
                self.road[c] = 1
        # 큰 것부터 칠해서 작은 것(안쪽 방)이 위에 남게
        for p in sorted(self.rect.values(), key=lambda r: -r['w'] * r['h']):
            kind = places[p['id']]['kind']
            target = self.outer if kind == 'outdoor' else self.inner
            for c in cells(p):
                target[c] = p['id']
        self.doors = {}  # (안 칸, 밖 칸) 양방향
        self.door_info = []
        # 울타리 야외 (W3a): 입구를 하나라도 그린 야외 장소. (건물)앞은 길과 같아 제외 (W3f)
        self.fenced = {d['place'] for d in layout.get('doors', [])
                       if d['place'] in places and places[d['place']]['kind'] == 'outdoor'
                       and not d['place'].endswith('_front')}
        for d in layout.get('doors', []):
            if d['place'] in places and places[d['place']]['kind'] == 'outdoor' and d['place'] not in self.fenced:
                self.door_info.append((d, []))  # (건물)앞의 문은 무시 (경고만)
                continue
            self._add_door(d)

    def idx(self, x, y):
        i = int((x - self.x0) / RES)
        j = int((y - self.y0) / RES)
        if 0 <= i < self.nx and 0 <= j < self.ny:
            return j * self.nx + i
        return None

    def center(self, c):
        return self.x0 + (c % self.nx + 0.5) * RES, self.y0 + (c // self.nx + 0.5) * RES

    def fence(self, c):
        """울타리 야외 안쪽 칸이면 그 장소 id, 아니면 None"""
        o = self.outer[c]
        return o if o in self.fenced else None

    def walk_out(self, c):
        """야외로 걸을 수 있는 칸 (W1): 실내가 아니고 길이거나 야외 장소"""
        return self.inner[c] is None and (self.road[c] or self.outer[c] is not None)

    def _add_door(self, d):
        r = self.rect.get(d['place'])
        if not r:
            return
        a, b = d['offset'], d['offset'] + d['width']
        pairs = []
        t = a + RES / 2
        while t < b:
            if d['side'] == 'N':
                inside, outside = (r['x'] + t, r['y'] + RES / 2), (r['x'] + t, r['y'] - RES / 2)
            elif d['side'] == 'S':
                inside, outside = (r['x'] + t, r['y'] + r['h'] - RES / 2), (r['x'] + t, r['y'] + r['h'] + RES / 2)
            elif d['side'] == 'W':
                inside, outside = (r['x'] + RES / 2, r['y'] + t), (r['x'] - RES / 2, r['y'] + t)
            else:
                inside, outside = (r['x'] + r['w'] - RES / 2, r['y'] + t), (r['x'] + r['w'] + RES / 2, r['y'] + t)
            ci, co = self.idx(*inside), self.idx(*outside)
            if ci is not None and co is not None:
                pairs.append((ci, co))
                self.doors.setdefault(ci, set()).add(co)
                self.doors.setdefault(co, set()).add(ci)
            t += RES
        self.door_info.append((d, pairs))

    def can_step(self, a, b):
        ia, ib = self.inner[a], self.inner[b]
        if ia is not None or ib is not None:
            if ia is not None and ia == ib:
                return True
            return b in self.doors.get(a, ())
        if not (self.walk_out(a) and self.walk_out(b)):
            return False
        # 울타리 경계는 입구로만 넘음 (W3a). 입구로 들어가 입구로 나가는 가로지르기는 허용 (W3c)
        return self.fence(a) == self.fence(b) or b in self.doors.get(a, ())

    def neighbors(self, c):
        i, j = c % self.nx, c // self.nx
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ni, nj = i + di, j + dj
            if 0 <= ni < self.nx and 0 <= nj < self.ny:
                n = nj * self.nx + ni
                if self.can_step(c, n):
                    yield n, RES
        for di, dj in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            ni, nj = i + di, j + dj
            if 0 <= ni < self.nx and 0 <= nj < self.ny:
                n = nj * self.nx + ni
                a, b = nj * self.nx + i, j * self.nx + ni  # 모서리 자르기 금지
                if self.can_step(c, a) and self.can_step(a, n) and self.can_step(c, b) and self.can_step(b, n):
                    yield n, RES * 1.41421356

    def dijkstra(self, src, targets):
        """src 칸에서 targets(칸 집합)까지 최단 거리 dict, 경로 되짚기용 prev"""
        left = set(targets)
        found = {}
        dist = {src: 0.0}
        prev = {}
        pq = [(0.0, src)]
        while pq and left:
            d, c = heapq.heappop(pq)
            if d > dist.get(c, 1e18):
                continue
            if c in left:
                found[c] = d
                left.discard(c)
            for n, w in self.neighbors(c):
                nd = d + w
                if nd < dist.get(n, 1e18):
                    dist[n] = nd
                    prev[n] = c
                    heapq.heappush(pq, (nd, n))
        return found, prev

    def path_points(self, prev, src, dst):
        """src → dst 칸 경로를 꺾은선 점 [[x, y], …]으로 (같은 방향 칸은 한 선분)"""
        cells = [dst]
        while cells[-1] != src:
            cells.append(prev[cells[-1]])
        cells.reverse()
        pts = [self.center(c) for c in cells]
        out = [pts[0]]
        for i in range(1, len(pts) - 1):
            ax, ay = out[-1]
            bx, by = pts[i]
            cx, cy = pts[i + 1]
            if abs((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)) > 1e-9:  # 방향이 바뀌는 점만 남김
                out.append(pts[i])
        out.append(pts[-1])
        return [[round(x, 2), round(y, 2)] for x, y in out]


# ───────────────────────── 계산 ─────────────────────────

def place_cells(g, pid):
    if g.places[pid]['kind'] == 'outdoor':  # 실내(건물·차)에 덮인 칸은 뺌
        return [c for c, v in enumerate(g.outer) if v == pid and g.inner[c] is None]
    return [c for c, v in enumerate(g.inner) if v == pid]


def ref_cell(g, layout, pid, issues):
    """거리 기준점 (W7): entry spot → 문 안쪽 → 가운데"""
    cells = set(place_cells(g, pid))
    if not cells:
        issues.append(('error', f'{pid}: 다른 장소에 완전히 덮여 칸이 없음', [pid]))
        return None
    for s in layout.get('spots', []):
        if s['place'] == pid and s['name'] == 'entry':
            c = g.idx(s['x'], s['y'])
            if c in cells:
                return c
            issues.append(('warn', f'{pid}/entry가 장소 밖에 있음', [pid]))
    for d, pairs in g.door_info:
        if d['place'] == pid and pairs:
            return pairs[len(pairs) // 2][0]
    r = g.rect[pid]
    cx, cy = r['x'] + r['w'] / 2, r['y'] + r['h'] / 2
    return min(cells, key=lambda c: (g.center(c)[0] - cx) ** 2 + (g.center(c)[1] - cy) ** 2)


def outdoor_owner(g):
    """야외 칸마다 가장 가까운 야외 장소 (길 위 다중 출발 BFS) — 이웃 판정용"""
    owner = [None] * len(g.outer)
    q = deque()
    for c, v in enumerate(g.outer):
        if v is not None and g.inner[c] is None:
            owner[c] = v
            q.append(c)
    while q:
        c = q.popleft()
        i, j = c % g.nx, c // g.nx
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ni, nj = i + di, j + dj
            if 0 <= ni < g.nx and 0 <= nj < g.ny:
                n = nj * g.nx + ni
                if owner[n] is None and g.walk_out(n) and g.can_step(c, n):  # 울타리는 입구로만 (W3d)
                    owner[n] = owner[c]
                    q.append(n)
    return owner


def compute(layout, places=None):
    """연결·거리·검사. 반환: {'links': [...], 'issues': [...], 'mpm': 분당 m}"""
    if places is None:
        places, _ = read_places()
    mpm = m_per_min()
    issues = []
    drawn = {p['id'] for p in layout['places']}
    for p in layout['places']:
        if p['id'] not in places:
            issues.append(('error', f'{p["id"]}: place.csv에 없는 장소', [p['id']]))
    for pid, r in places.items():
        if pid not in drawn:
            issues.append(('info', f'{pid}: 아직 그리지 않음', [pid]))
    try:
        for r in read_rows(os.path.join(DATA, 'place_link.csv')):
            gone = [x for x in (r['from'], r['to']) if x not in places]
            if gone:
                issues.append(('error', f'place_link {r["from"]} ↔ {r["to"]}: place.csv에 없는 장소 {"/".join(gone)} — [place_link에 쓰기]로 지움', []))
    except (OSError, KeyError):
        pass
    g = Grid(layout, places)
    owner = outdoor_owner(g)

    # 문 검사 (W4)
    door_count = {}
    for d, pairs in g.door_info:
        pid = d['place']
        door_count[pid] = door_count.get(pid, 0) + 1
        kind = places[pid]['kind']
        parent = places[pid]['parent']
        if kind == 'outdoor':
            if pid not in g.fenced:
                issues.append(('warn', f'{pid}: (건물)앞은 길과 같아 입구를 그리지 않음 — 무시됨 (W2·W3f)', [pid]))
                continue
            bad = sum(1 for _, co in pairs if not g.walk_out(co) or g.fence(co) == pid)
            if bad:
                issues.append(('warn', f'{pid}: 입구 폭 중 {bad}칸이 바깥 걸을 곳에 닿지 않음 (W3b)', [pid]))
            continue
        if d['width'] < 0.8:
            issues.append(('warn', f'{pid}: 문 폭 {d["width"]} m < 0.8 m', [pid]))
        outs = [co for _, co in pairs]
        bad = 0
        for co in outs:
            if parent and places.get(parent, {}).get('kind') != 'outdoor' and parent in drawn:
                ok = g.inner[co] == parent
            else:
                ok = g.walk_out(co)
            bad += not ok
        if bad:
            issues.append(('warn', f'{pid}: 문 폭 중 {bad}칸이 나갈 곳(parent 또는 걸을 곳)에 닿지 않음 (W4)', [pid]))
        elif parent and places.get(parent, {}).get('kind') == 'outdoor':
            owners = {owner[co] for co in outs}
            if parent in drawn and parent not in owners:
                issues.append(('warn', f'{pid}: 문이 parent({parent})가 아닌 {"/".join(o or "길" for o in owners)} 쪽으로 열림', [pid]))
    for pid in drawn & set(places):
        if places[pid]['kind'] in ('building', 'room', 'vehicle') and not door_count.get(pid):
            issues.append(('warn', f'{pid}: 문 없음', [pid]))
        # 방이 자기 건물 사각형 밖으로 나감 (가까운 building 조상 기준, 숙소처럼 건물이 없으면 검사 안 함)
        par = places[pid]['parent']
        while par and places.get(par, {}).get('kind') == 'room':
            par = places[par]['parent']
        if places[pid]['kind'] == 'room' and par in g.rect and places[par]['kind'] == 'building':
            r, q = g.rect[pid], g.rect[par]
            if r['x'] < q['x'] - 1e-6 or r['y'] < q['y'] - 1e-6 or r['x'] + r['w'] > q['x'] + q['w'] + 1e-6 or r['y'] + r['h'] > q['y'] + q['h'] + 1e-6:
                issues.append(('warn', f'{pid}: parent({par}) 사각형 밖으로 나감 (W5)', [pid]))

    issues.extend(check_spots(layout, places))
    issues.extend(check_door_spots(g, layout))

    # 연결 후보: 부모 연결 + 야외 이웃 (W6)
    pairs = set()
    for pid in drawn & set(places):
        par = places[pid]['parent']
        if par and par in drawn:
            pairs.add((pid, par))
    for c, o in enumerate(owner):
        if o is None:
            continue
        i, j = c % g.nx, c // g.nx
        for ni, nj in ((i + 1, j), (i, j + 1)):
            if ni < g.nx and nj < g.ny:
                n = nj * g.nx + ni
                o2 = owner[n]
                if o2 and o2 != o and g.can_step(c, n):
                    a, b = sorted((o, o2), key=lambda p: int(places[p]['num'] or 0))
                    pairs.add((a, b))

    # 열린 통로 (RM8): 자식 장소의 문 중 문짝 없는 것이 있으면 parent 연결 = 열린 통로
    opening = {}
    for d, _ in g.door_info:
        if d.get('opening'):
            opening[d['place']] = True
            if places[d['place']].get('lock_init') in ('locked', 'sealed'):
                issues.append(('warn', f'{d["place"]}: 열린 통로가 있는 장소는 잠글 수 없음 — lock_init을 open으로 (RM8)', [d['place']]))
    refs = {}
    for pid in drawn & set(places):
        refs[pid] = ref_cell(g, layout, pid, issues)
    by_src = {}
    for a, b in pairs:
        by_src.setdefault(a, set()).add(b)
    links, failed = [], []
    for a, bs in by_src.items():
        if refs.get(a) is None:
            continue
        tgt = {refs[b]: b for b in bs if refs.get(b) is not None}
        found, prev = g.dijkstra(refs[a], tgt.keys())
        for cell, b in tgt.items():
            if cell in found:
                m = found[cell]
                links.append({'from': a, 'to': b, 'meters': round(m, 1),
                              'path': g.path_points(prev, refs[a], cell),
                              'minutes': max(1, math.ceil(m / mpm - 1e-9)),
                              'parent': places[a]['parent'] == b,
                              'opening': opening.get(a, False) and places[a]['parent'] == b})
            else:
                failed.append([a, b])
                issues.append(('error', f'{a} ↔ {b}: 길이 이어지지 않음 (문·길 확인)', [a, b]))
    # 걸어서 닿지 못하는 장소
    reach = {}
    for l in links:
        reach.setdefault(l['from'], set()).add(l['to'])
        reach.setdefault(l['to'], set()).add(l['from'])
    in_failed = {p for pair in failed for p in pair}
    for pid in drawn & set(places):
        if pid not in reach and pid not in in_failed:
            issues.append(('warn', f'{pid}: 어떤 장소와도 연결되지 않음 (길에 닿게)', [pid]))
    links.sort(key=lambda l: (int(places[l['from']]['num'] or 0), int(places[l['to']]['num'] or 0)))
    order = {'error': 0, 'warn': 1, 'info': 2}
    issues.sort(key=lambda x: order[x[0]])
    return {'links': links, 'failed': failed,
            'issues': [{'level': a, 'msg': b, 'ids': c} for a, b, c in issues], 'mpm': mpm}


def check_door_spots(g, layout):
    """문 앞 spot door_{이름} (system.md SP17): 장소마다 문 앞 이름을 계산해 겹침·이름 빠짐 검사"""
    out = []
    def at(c):
        return g.inner[c] or g.outer[c] or None
    names = {}  # 장소 → [(문 앞 이름, 문 id)]
    for d, pairs in g.door_info:
        if not pairs:
            continue
        own = d['place']
        beyond = {at(co) for _, co in pairs}
        nm = d.get('name')
        if not nm:
            if len(beyond) != 1 or None in beyond:
                out.append(('error', f'{own}/{d["id"]}: 문 너머가 장소 하나가 아님(길 등) — 문에 이름을 적어야 함 (SP17-2)', [own]))
                continue
            nm = next(iter(beyond))
        names.setdefault(own, []).append((DOOR_PREFIX + nm, d['id']))
        for b in beyond:
            if b and b != own:
                names.setdefault(b, []).append((DOOR_PREFIX + own, d['id']))
    spot_names = {(s['place'], s['name']) for s in layout.get('spots', [])} | {(d['place'], d['name']) for d in read_spots()}
    for pid, lst in names.items():
        seen = {}
        for n, did in lst:
            if n in seen and seen[n] != did:
                out.append(('error', f'{pid}/{n}: 문 앞 이름이 겹침 ({seen[n]} · {did}) — 문에 이름을 적어 구분 (SP17-2·SP17-5)', [pid]))
            seen.setdefault(n, did)
            if (pid, n) in spot_names:
                out.append(('error', f'{pid}/{n}: 문 앞 이름이 spot 이름과 겹침 (SP17-5)', [pid]))
    return out


def check_spots(layout, places):
    """spot 이름 규칙 SP10~SP16 · entry/i_entry · spot.csv 대조 · 침대 (BD)"""
    out = []
    defs = read_spots()
    known = {(d['place'], d['name']) for d in defs}
    seen = set()
    for d in defs:
        key = (d['place'], d['name'])
        if d['place'] not in places:
            out.append(('error', f'spot.csv {d["place"]}/{d["name"]}: place.csv에 없는 장소 (SP15)', []))
        if key in seen:
            out.append(('error', f'spot.csv {d["place"]}/{d["name"]}: 같은 장소·같은 이름 중복 (SP15)', [d['place']]))
        seen.add(key)
        if d['name'] in SPOT_IMPLICIT:
            out.append(('warn', f'spot.csv {d["place"]}/{d["name"]}: entry·i_entry는 적지 않음 (SP2)', [d['place']]))
        if d['name'].startswith(DOOR_PREFIX):
            out.append(('error', f'spot.csv {d["place"]}/{d["name"]}: door_는 문에서 자동으로 생김 — 적지 않음 (SP17)', [d['place']]))
        if d['name'].startswith('bed_') and d.get('slots') not in ('', '0', None):
            out.append(('warn', f'spot.csv {d["place"]}/{d["name"]}: 침대 spot은 하위 slot 없음 (SP9)', [d['place']]))
    by_place = {}
    for s in layout.get('spots', []):
        by_place.setdefault(s['place'], []).append(s)
        name, pid = s['name'], s['place']
        if not SPOT_NAME.match(name):
            out.append(('error', f'{pid}/{name}: spot 이름은 영어 소문자 snake_case (SP10)', [pid]))
        if name.startswith(DOOR_PREFIX):
            out.append(('error', f'{pid}/{name}: door_는 문에서 자동으로 생김 — spot으로 찍지 않음 (SP17)', [pid]))
            continue
        if name.startswith(pid + '_'):
            out.append(('warn', f'{pid}/{name}: 장소 이름을 붙이지 않음 (SP10)', [pid]))
        if name not in SPOT_IMPLICIT and (pid, name) not in known:
            out.append(('warn', f'{pid}/{name}: spot.csv에 없음 — 편집기에서 저장하면 추가 (SP2)', [pid]))
        r = next((p for p in layout['places'] if p['id'] == pid), None)
        if r and not (r['x'] <= s['x'] <= r['x'] + r['w'] and r['y'] <= s['y'] <= r['y'] + r['h']):
            out.append(('warn', f'{pid}/{name}: 장소 사각형 밖', [pid]))
    for pid, ss in by_place.items():
        names = [s['name'] for s in ss]
        for n in set(names):
            if names.count(n) > 1:
                out.append(('error', f'{pid}/{n}: 같은 장소 안에서 이름 중복 (SP11)', [pid]))
    drawn = {p['id'] for p in layout['places']}
    placed = {(s['place'], s['name']) for s in layout.get('spots', [])}
    missing = [pid for pid in drawn if pid in places
               and not {(pid, n) for n in SPOT_IMPLICIT} <= placed]
    if missing:
        out.append(('info', f'entry·i_entry 위치를 안 찍은 장소 {len(missing)}곳 (SP2·SP8-2)', missing))
    unplaced = [d for d in defs if d['place'] in drawn and (d['place'], d['name']) not in placed]
    if unplaced:
        out.append(('info', f'spot.csv에 있는데 위치를 안 찍은 spot {len(unplaced)}개', sorted({d['place'] for d in unplaced})))
    try:
        for ch in read_rows(os.path.join(DATA, 'character.csv')):
            if ch.get('kind') not in ('npc', 'player'):  # 라디오·마못은 침대 없음
                continue
            home, bed = ch['home'], ch.get('bed', '')
            if not bed:
                out.append(('warn', f'{ch["id"]}: character.csv의 bed가 비어 있음 (BD3)', [home]))
            elif (home, bed) not in known:
                out.append(('error', f'{ch["id"]}: bed {home}/{bed}가 spot.csv에 없음 (SP15)', [home]))
    except (OSError, KeyError):
        pass
    return out


def plan_links(result, layout, places, groups):
    """새 place_link 내용과 바뀌는 점. 그리지 않은 장소가 낀 기존 행은 그대로 둠.
    place.csv에서 없어진 id가 낀 행은 지움 (이름을 바꾼 장소의 옛 행)"""
    path = os.path.join(DATA, 'place_link.csv')
    with open(path, encoding='utf-8') as f:
        rows = list(csv.reader(f))
    head3 = rows[:3]
    old = [r for r in rows[3:] if r and not r[0].startswith('#')]
    drawn = {p['id'] for p in layout['places']}
    key = lambda a, b: frozenset((a, b))
    old_by = {key(r[0], r[1]): r for r in old}
    new_rows, seen = [], set()
    for l in result['links']:
        k = key(l['from'], l['to'])
        seen.add(k)
        o = old_by.get(k)
        fixed = o[3] if o else ''
        oneway = o[4] if o else 'FALSE'
        a, b = (o[0], o[1]) if o else (l['from'], l['to'])
        note = '임시 / parent 연결 (편집기 계산)' if l['parent'] else '임시 / 편집기 계산'
        new_rows.append([a, b, str(l['minutes']), fixed, oneway, 'TRUE' if l.get('opening') else 'FALSE', note])
    failed = {key(a, b) for a, b in result.get('failed', [])}
    kept, removed = [], []
    for r in old:
        k = key(r[0], r[1])
        if k in seen:
            continue
        if r[0] not in places or r[1] not in places:
            removed.append(r + ['place.csv에 없는 장소'])
            continue
        # 길이 안 이어진 연결·그리지 않은 장소·한 방향 행은 기존 값 그대로 둠
        if r[0] in drawn and r[1] in drawn and r[4] != 'TRUE' and k not in failed:
            removed.append(r)
        else:
            kept.append(r)
    changes = []
    for r in new_rows:
        o = old_by.get(key(r[0], r[1]))
        if not o:
            changes.append({'type': 'add', 'from': r[0], 'to': r[1], 'old': '', 'new': r[2]})
        elif o[2] != r[2] or (len(o) > 6 and o[5] != r[5]):
            op = ' · 열린 통로' if r[5] == 'TRUE' else ''
            changes.append({'type': 'change', 'from': r[0], 'to': r[1], 'old': o[2], 'new': r[2] + op})
    for r in removed:
        changes.append({'type': 'remove', 'from': r[0], 'to': r[1], 'old': r[2], 'new': '', 'fixed': r[3],
                        'why': r[7] if len(r) > 7 else ''})
    # 구역별로 배치: 부모 연결은 자식의 구역, 야외 연결은 맨 아래
    gid = {pid: i for i, gr in enumerate(groups) for pid in gr['ids']}
    order_num = lambda p: int(places.get(p, {}).get('num') or 0)
    all_rows = new_rows + kept
    parent_rows = [r for r in all_rows if places.get(r[0], {}).get('parent') == r[1]]
    other = [r for r in all_rows if r not in parent_rows]
    lines = [','.join(h) for h in head3]
    for i, gr in enumerate(groups):
        rs = sorted([r for r in parent_rows if gid.get(r[0]) == i], key=lambda r: order_num(r[0]))
        if rs:
            lines.append(f'#────────── {gr["title"]} ──────────,,,,,,')
            lines += [','.join(r) for r in rs]
    if other:
        lines.append('#────────── 야외끼리 연결 ──────────,,,,,,')
        lines += [','.join(r) for r in sorted(other, key=lambda r: (order_num(r[0]), order_num(r[1])))]
    return '\n'.join(lines) + '\n', changes


def write_links(text):
    path = os.path.join(DATA, 'place_link.csv')
    bak = os.path.join(MAP, 'backup')
    os.makedirs(bak, exist_ok=True)
    shutil.copy(path, os.path.join(bak, 'place_link_before_write.csv'))
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


# ───────────────────────── 지도 그림 ─────────────────────────

def short_label(pid, places):
    """지도에 쓸 짧은 이름: 건물 = 건물 이름, 방 = 방 이름"""
    name = places[pid]['name']
    kind = places[pid]['kind']
    if ' ' in name and kind in ('building', 'room'):
        head, tail = name.split(' ', 1)
        return head if kind == 'building' else tail
    return name


def build_svg(layout, places, result, px=10):
    rects = layout['places'] + layout.get('roads', [])
    minx = min(r['x'] for r in rects) - 6
    miny = min(r['y'] for r in rects) - 6
    maxx = max(r['x'] + r['w'] for r in rects) + 6
    maxy = max(r['y'] + r['h'] for r in rects) + 12
    W, H = (maxx - minx) * px, (maxy - miny) * px
    X = lambda v: (v - minx) * px
    Y = lambda v: (v - miny) * px
    font = 'font-family="Apple SD Gothic Neo, Noto Sans KR, sans-serif"'
    col = {'road': '#6d6658', 'outdoor': '#3e5a3e', 'front': '#5e6e5e', 'building': '#2f2f2f',
           'room': '#3a3a3a', 'vehicle': '#7a3b3b'}
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:.0f} {H:.0f}">',
         f'<rect width="100%" height="100%" fill="#4d4d4d"/>',
         f'<text x="16" y="28" fill="#ddd" font-size="18" {font}>마을 지도 (임시) — map/layout.json에서 생성</text>']
    for r in layout.get('roads', []):
        s.append(f'<rect x="{X(r["x"]):.1f}" y="{Y(r["y"]):.1f}" width="{r["w"] * px:.1f}" height="{r["h"] * px:.1f}" fill="{col["road"]}"/>')

    def style(pid):
        k = places[pid]['kind']
        return ('front' if pid.endswith('_front') else 'outdoor') if k == 'outdoor' else k

    order = {'outdoor': 0, 'front': 1, 'building': 2, 'room': 3, 'vehicle': 4}
    lay = [p for p in layout['places'] if p['id'] in places]
    fenced = {d['place'] for d in layout.get('doors', []) if d['place'] in places
              and places[d['place']]['kind'] == 'outdoor' and not d['place'].endswith('_front')}
    for p in sorted(lay, key=lambda p: (order[style(p['id'])], -p['w'] * p['h'])):
        st = style(p['id'])
        dash = ' stroke-dasharray="4 3"' if st == 'room' else ''
        stroke = '#c9b27a" stroke-width="3' if p['id'] in fenced else '#1c1c1c" stroke-width="1'  # 울타리
        s.append(f'<rect x="{X(p["x"]):.1f}" y="{Y(p["y"]):.1f}" width="{p["w"] * px:.1f}" height="{p["h"] * px:.1f}" '
                 f'fill="{col[st]}" stroke="{stroke}"{dash}/>')
    rect = {p['id']: p for p in lay}
    for d in layout.get('doors', []):
        r = rect.get(d['place'])
        if not r:
            continue
        x1, y1, x2, y2 = door_segment(r, d)
        dash = ' stroke-dasharray="3 2"' if d.get('opening') else ''
        s.append(f'<line x1="{X(x1):.1f}" y1="{Y(y1):.1f}" x2="{X(x2):.1f}" y2="{Y(y2):.1f}" stroke="#ff9d3b" stroke-width="4"{dash}/>')
    for p in lay:
        size = 11 if style(p['id']) in ('front', 'vehicle', 'room') else 14
        cx, cy = X(p['x'] + p['w'] / 2), Y(p['y'] + p['h'] / 2)
        if style(p['id']) == 'building' and any(places[q['id']]['parent'] == p['id'] for q in lay):
            cy = Y(p['y']) + 16  # 방이 있는 건물은 이름을 위쪽에
        vertical = p['h'] > p['w'] * 2 and p['w'] < 4
        rot = f' transform="rotate(-90 {cx:.1f} {cy:.1f})"' if vertical else ''
        s.append(f'<text x="{cx:.1f}" y="{cy + size / 3:.1f}" fill="#f2f2f2" font-size="{size}" text-anchor="middle" {font}{rot}>{short_label(p["id"], places)}</text>')
    if result:
        for l in result['links']:
            if l['parent'] or not l.get('path'):
                continue
            pts = ' '.join(f'{X(x):.1f},{Y(y):.1f}' for x, y in l['path'])
            s.append(f'<polyline points="{pts}" fill="none" stroke="#6fb7dd" stroke-width="1.5" stroke-dasharray="5 4" opacity="0.8"/>')
            mx, my = path_mid(l['path'])
            mx, my = X(mx), Y(my)
            s.append(f'<circle cx="{mx:.1f}" cy="{my:.1f}" r="9" fill="#1f3f55" stroke="#6fb7dd"/>')
            s.append(f'<text x="{mx:.1f}" y="{my + 4:.1f}" fill="#fff" font-size="11" text-anchor="middle" {font}>{l["minutes"]}</text>')
    ly = H - 4 * px
    s.append(f'<text x="20" y="{ly:.0f}" fill="#ddd" font-size="13" {font}>길 = 갈색 띠 · 문 = 주황 선 · 점선 숫자 = 야외 연결 이동 시간(분, 임시) · 10 m = {10 * px}px · 게임 1분 ≈ {result["mpm"] if result else 6:g} m</text>')
    s.append('</svg>')
    return '\n'.join(s), W, H


def path_mid(pts):
    """꺾은선 길이의 가운데 점"""
    seg = [math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1)]
    half = sum(seg) / 2
    for i, d in enumerate(seg):
        if half <= d and d > 0:
            f = half / d
            return pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f
        half -= d
    return pts[-1][0], pts[-1][1]


def door_segment(r, d):
    a, b = d['offset'], d['offset'] + d['width']
    if d['side'] == 'N':
        return r['x'] + a, r['y'], r['x'] + b, r['y']
    if d['side'] == 'S':
        return r['x'] + a, r['y'] + r['h'], r['x'] + b, r['y'] + r['h']
    if d['side'] == 'W':
        return r['x'], r['y'] + a, r['x'], r['y'] + b
    return r['x'] + r['w'], r['y'] + a, r['x'] + r['w'], r['y'] + b


def to_png(svg_path, png_path, W, H):
    """macOS qlmanage로 PNG 변환 (정사각형으로 나오므로 잘라 냄). 없으면 건너뜀"""
    if not shutil.which('qlmanage') or not shutil.which('sips'):
        return False
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(['qlmanage', '-t', '-s', str(int(max(W, H))), '-o', tmp, svg_path],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        out = os.path.join(tmp, os.path.basename(svg_path) + '.png')
        if not os.path.exists(out):
            return False
        subprocess.run(['sips', '-c', str(int(H)), str(int(W)), '--cropOffset', '0', '0', out, '--out', png_path],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    return True


def render(layout, places, result):
    svg, W, H = build_svg(layout, places, result)
    svg_path = os.path.join(MAP, 'town_map.svg')
    with open(svg_path, 'w', encoding='utf-8') as f:
        f.write(svg)
    to_png(svg_path, os.path.join(MAP, 'town_map.png'), W, H)


# ───────────────────────── 실행 ─────────────────────────

def main():
    places, groups = read_places()
    layout = load_layout()
    result = compute(layout, places)
    render(layout, places, result)
    text, changes = plan_links(result, layout, places, groups)
    print(f'지도: map/town_map.svg · map/town_map.png (1분 = {result["mpm"]:g} m)')
    print(f'연결 {len(result["links"])}개 · place_link 변경 {len(changes)}개')
    for c in changes:
        print(f'  {c["type"]:6} {c["from"]} ↔ {c["to"]}: {c["old"] or "-"} → {c["new"] or "-"}')
    lv = {'error': '오류', 'warn': '경고', 'info': '참고'}
    for i in result['issues']:
        if i['level'] != 'info' or '--all' in sys.argv:
            print(f'  [{lv[i["level"]]}] {i["msg"]}')
    info = sum(1 for i in result['issues'] if i['level'] == 'info')
    if info and '--all' not in sys.argv:
        print(f'  (참고 {info}개는 --all로 보기)')
    if '--write' in sys.argv:
        write_links(text)
        print('csv_edited/place_link.csv에 썼음 (이전 파일: map/backup/place_link_before_write.csv)')


if __name__ == '__main__':
    main()
