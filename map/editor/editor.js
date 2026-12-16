// 배치 편집기 — 마을 레이아웃(임시)용. 빌드 없이 바로 실행되는 순수 JavaScript.
// 좌표 단위는 m. 데이터 = map/layout.json (places · roads · doors · spots)
'use strict';

/**
 * @typedef {{x:number, y:number, w:number, h:number}} Rect
 * @typedef {Rect & {id:string}} PlaceRect           장소 사각형 (id = place.csv id)
 * @typedef {Rect & {id:string}} Road                길 사각형 (id = road_n)
 * @typedef {{id:string, place:string, side:'N'|'E'|'S'|'W', offset:number, width:number, opening?:boolean, name?:string}} Door   name = 문 앞 spot 이름 door_{name} (비우면 너머 장소 id, SP17)
 * @typedef {{id:string, place:string, name:string, x:number, y:number}} Spot   위치만 (이름 목록은 spot.csv, SP2)
 * @typedef {{place:string, name:string, slots:string, anim:string, _note:string}} SpotDef   spot.csv 한 행 (SP16)
 * @typedef {{image:string, x:number, y:number, scale:number, opacity:number, visible:boolean}} Background
 * @typedef {{version:number, unit:string, grid:number, background:Background,
 *            places:PlaceRect[], roads:Road[], doors:Door[], spots:Spot[]}} Layout
 * @typedef {{id:string, num:string, kind:string, name:string, parent:string}} PlaceInfo
 * @typedef {{type:'place'|'road'|'door'|'spot', id:string}} Selection
 */

const SNAP = 0.5;          // 장소·길·spot 격자 (m)
const DOOR_SNAP = 0.25;    // 문 격자 (m)
const DOOR_DEFAULT = 1.0;  // 클릭만 했을 때 문 폭 (m)
const MIN_SIZE = 0.5;
const SPOT_NAME = /^[a-z][a-z0-9_]*$/;
const SPOT_IMPLICIT = ['entry', 'i_entry'];  // 모든 장소에 있음 — spot.csv에 안 적음 (SP2)
const COLORS = {
  road: '#6d6658', outdoor: '#3e5a3e', front: '#5e6e5e', building: '#2f2f2f',
  room: '#3a3a3a', vehicle: '#7a3b3b', door: '#ff9d3b', link: '#6fb7dd',
};

const $ = (s) => /** @type {HTMLElement} */ (document.querySelector(s));
const svg = /** @type {SVGSVGElement} */ (/** @type {unknown} */ ($('#canvas')));
const world = $('#world');

/** 전체 상태 */
const S = {
  /** @type {Layout} */ layout: /** @type {Layout} */ ({}),
  /** @type {Record<string, PlaceInfo>} */ places: {},
  /** @type {{title:string, ids:string[]}[]} */ groups: [],
  tool: 'select',
  /** @type {Selection|null} */ sel: null,
  /** @type {string|null} */ pending: null,          // 장소 도구로 그릴 장소 id
  /** @type {SpotDef[]} */ spotDefs: [],             // csv_edited/spot.csv
  /** @type {{place:string, name:string}|null} */ pendingSpot: null,  // spot 도구로 찍을 spot
  view: { scale: 8, ox: 40, oy: 40 },                // 화면 px = 세계 m × scale + o
  layers: { bg: true, roads: true, places: true, doors: true, spots: true, missing: false },
  listShow: 'all',                                   // 장소 목록 거르기: all · missing · undrawn · nodoor · nospot
  overviewMissing: true,                             // 현황 창: 빠진 것만
  linkMode: 'sel',                                   // sel · all · num · off
  /** @type {string|null} */ hl: null,              // 강조한 연결 'from|to'
  /** @type {string[]} */ undo: [],
  /** @type {string[]} */ redo: [],
  dirty: false,
  /** @type {any} */ result: null,                    // 서버 계산 결과
  bgSize: { w: 0, h: 0 },
  /** @type {any} */ drag: null,
  space: false,
  cursor: { x: 0, y: 0 },
};

// ───────────────────────── 기본 함수 ─────────────────────────

const snap = (v, s = SNAP) => Math.round(v / s) * s;
const round2 = (v) => Math.round(v * 100) / 100;
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

/** @param {string} pid */
function kindOf(pid) {
  const p = S.places[pid];
  if (!p) return 'building';
  if (p.kind === 'outdoor') return pid.endsWith('_front') ? 'front' : 'outdoor';
  return p.kind;
}

/** 지도에 쓸 짧은 이름: 건물 = 건물 이름, 방 = 방 이름 */
function shortLabel(pid) {
  const p = S.places[pid];
  if (!p) return pid;
  const i = p.name.indexOf(' ');
  if (i < 0 || p.kind === 'outdoor' || p.kind === 'vehicle') return p.name;
  return p.kind === 'building' ? p.name.slice(0, i) : p.name.slice(i + 1);
}

/** @param {string} pid */
const rectOf = (pid) => S.layout.places.find((p) => p.id === pid) || null;

/** 그 장소에 있어야 할 spot 이름: entry · i_entry + spot.csv 순서 */
function spotNamesOf(pid) {
  return [...SPOT_IMPLICIT, ...S.spotDefs.filter((d) => d.place === pid).map((d) => d.name)];
}

/** spot.csv 행 (entry·i_entry는 null) */
const spotDef = (pid, name) => S.spotDefs.find((d) => d.place === pid && d.name === name) || null;

/** spot.csv에 있거나 entry·i_entry인가 */
const spotKnown = (s) => SPOT_IMPLICIT.includes(s.name) || !!spotDef(s.place, s.name);

/** 위치를 찍은 spot */
const placedSpot = (pid, name) => S.layout.spots.find((s) => s.place === pid && s.name === name) || null;

/** 문이 있어야 하는 장소 (W4): 건물·방·차 */
const needsDoor = (pid) => ['building', 'room', 'vehicle'].includes(S.places[pid]?.kind);

/**
 * 장소 하나의 진행 상황 — 장소 목록·현황 창·캔버스 강조·상태 줄이 함께 씀
 * @returns {{drawn:boolean, door:boolean|null, spots:string[], missing:string[], todo:boolean}}
 */
function progressOf(pid) {
  const drawn = !!rectOf(pid);
  const door = needsDoor(pid) ? S.layout.doors.some((d) => d.place === pid) : null;
  const spots = spotNamesOf(pid);
  const missing = spots.filter((n) => !placedSpot(pid, n));
  return { drawn, door, spots, missing, todo: !drawn || door === false || missing.length > 0 };
}

/** 전체 합계 */
function progressTotal() {
  const t = { places: 0, drawn: 0, doorNeed: 0, doorOk: 0, spots: 0, spotOk: 0 };
  for (const pid of Object.keys(S.places)) {
    const g = progressOf(pid);
    t.places++;
    if (g.drawn) t.drawn++;
    if (g.door !== null) { t.doorNeed++; if (g.door) t.doorOk++; }
    t.spots += g.spots.length;
    t.spotOk += g.spots.length - g.missing.length;
  }
  return t;
}

/** 장소 목록 거르기에 맞는가 */
function matchShow(g) {
  switch (S.listShow) {
    case 'missing': return g.todo;
    case 'undrawn': return !g.drawn;
    case 'nodoor': return g.door === false;
    case 'nospot': return g.missing.length > 0;
    default: return true;
  }
}

/** 작은 표시 (안 그림 · 문 없음 · spot n) */
function badgesOf(g) {
  const b = [];
  if (!g.drawn) b.push('<span class="badge undrawn">안 그림</span>');
  if (g.door === false && g.drawn) b.push('<span class="badge nodoor">문 없음</span>');
  if (g.missing.length) b.push(`<span class="badge nospot" title="${esc(g.missing.join(', '))}">spot ${g.missing.length}</span>`);
  return b.join('');
}

/** 장소로 가기: 그렸으면 선택하고 화면 가운데로, 안 그렸으면 장소 도구로 그릴 준비 */
function gotoPlace(pid) {
  const r = rectOf(pid);
  if (r) {
    S.sel = { type: 'place', id: pid };
    S.pending = null;
    setTool('select');
    centerOn(r);
  } else {
    S.sel = null;
    S.pending = pid;
    setTool('place');
  }
  renderAll();
}

/** 안 찍은 spot 찍기 모드 (장소 속성의 ○ · 현황 창) */
function startSpot(pid, name) {
  const done = placedSpot(pid, name);
  if (done) { S.sel = { type: 'spot', id: done.id }; S.pendingSpot = null; setTool('select'); renderAll(); return; }
  const r = rectOf(pid);
  if (!r) { gotoPlace(pid); flash('장소를 먼저 그려 주세요'); return; }
  S.sel = { type: 'place', id: pid };
  centerOn(r);
  S.pendingSpot = { place: pid, name };
  setTool('spot');
  renderAll();
  flash(`${name}: 「${S.places[pid]?.name || pid}」 안을 눌러 위치를 찍으세요 (Esc = 취소)`);
}

/** @param {Rect} a @param {Rect} b  a가 b 안에 완전히 들어감 */
const inside = (a, b) => a.x >= b.x - 1e-6 && a.y >= b.y - 1e-6
  && a.x + a.w <= b.x + b.w + 1e-6 && a.y + a.h <= b.y + b.h + 1e-6;

/** @param {Rect} r @param {number} x @param {number} y */
const contains = (r, x, y) => x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h;

/** 화면 좌표 → 세계 좌표 (m) */
function toWorld(ev) {
  const b = svg.getBoundingClientRect();
  return { x: (ev.clientX - b.left - S.view.ox) / S.view.scale, y: (ev.clientY - b.top - S.view.oy) / S.view.scale };
}

/** @param {'road'|'door'|'spot'} prefix */
function newId(prefix) {
  const list = prefix === 'road' ? S.layout.roads : prefix === 'door' ? S.layout.doors : S.layout.spots;
  let n = 1;
  for (const o of list) {
    const m = o.id.match(/_(\d+)$/);
    if (m) n = Math.max(n, Number(m[1]) + 1);
  }
  return `${prefix}_${n}`;
}

/** 문이 붙은 면의 길이 */
function sideLength(r, side) {
  return side === 'N' || side === 'S' ? r.w : r.h;
}

/** 문 선분 [x1, y1, x2, y2] */
function doorSegment(d) {
  const r = rectOf(d.place);
  if (!r) return null;
  const a = d.offset;
  const b = d.offset + d.width;
  if (d.side === 'N') return [r.x + a, r.y, r.x + b, r.y];
  if (d.side === 'S') return [r.x + a, r.y + r.h, r.x + b, r.y + r.h];
  if (d.side === 'W') return [r.x, r.y + a, r.x, r.y + b];
  return [r.x + r.w, r.y + a, r.x + r.w, r.y + b];
}

/** 문을 면 안으로 맞춤 */
function clampDoor(d) {
  const r = rectOf(d.place);
  if (!r) return;
  const len = sideLength(r, d.side);
  d.width = Math.min(Math.max(d.width, DOOR_SNAP), len);
  d.offset = Math.min(Math.max(d.offset, 0), len - d.width);
}

// ───────────────────────── 기록 (되돌리기) ─────────────────────────

function snapshot() {
  S.undo.push(JSON.stringify(S.layout));
  if (S.undo.length > 100) S.undo.shift();
  S.redo = [];
}

function markDirty() {
  S.dirty = true;
  S.result = null;  // 배치가 바뀌면 계산 결과는 낡음
  updateStatus();
}

function undo() {
  if (!S.undo.length) return;
  S.redo.push(JSON.stringify(S.layout));
  S.layout = JSON.parse(/** @type {string} */ (S.undo.pop()));
  afterHistory();
}

function redo() {
  if (!S.redo.length) return;
  S.undo.push(JSON.stringify(S.layout));
  S.layout = JSON.parse(/** @type {string} */ (S.redo.pop()));
  afterHistory();
}

function afterHistory() {
  if (S.sel && !findSel(S.sel)) S.sel = null;
  markDirty();
  renderAll();
}

/** @param {Selection} sel */
function findSel(sel) {
  if (sel.type === 'place') return rectOf(sel.id);
  if (sel.type === 'road') return S.layout.roads.find((o) => o.id === sel.id) || null;
  if (sel.type === 'door') return S.layout.doors.find((o) => o.id === sel.id) || null;
  return S.layout.spots.find((o) => o.id === sel.id) || null;
}

// ───────────────────────── 그리기 ─────────────────────────

function renderAll() {
  renderWorld();
  renderPlaceList();
  renderProps();
  renderLinks();
  renderIssues();
  updateStatus();
}

function renderWorld() {
  const { scale, ox, oy } = S.view;
  const px = 1 / scale;  // 화면 1px의 세계 길이
  const L = S.layers;
  const out = [];
  out.push('<rect x="-1000" y="-1000" width="3000" height="3000" fill="url(#grid5)"/>');
  const bg = S.layout.background;
  if (L.bg && bg && S.bgSize.w) {
    out.push(`<image href="/${esc(bg.image)}" x="${bg.x}" y="${bg.y}" width="${S.bgSize.w * bg.scale}" height="${S.bgSize.h * bg.scale}" opacity="${bg.opacity}" style="pointer-events:none"/>`);
  }
  if (L.roads) {
    for (const r of S.layout.roads) {
      out.push(`<rect x="${r.x}" y="${r.y}" width="${r.w}" height="${r.h}" fill="${COLORS.road}" opacity="0.92" data-type="road" data-id="${r.id}"/>`);
    }
  }
  const order = { outdoor: 0, front: 1, building: 2, room: 3, vehicle: 4 };
  const list = [...S.layout.places].sort((a, b) => (order[kindOf(a.id)] - order[kindOf(b.id)]) || (b.w * b.h - a.w * a.h));
  if (L.places) {
    for (const p of list) {
      const k = kindOf(p.id);
      const dash = k === 'room' ? ` stroke-dasharray="${4 * px} ${3 * px}"` : '';
      const fence = isFenced(p.id);
      const stroke = !S.places[p.id] ? '#e5645a' : fence ? '#c9b27a' : '#151515';  // 울타리 = 황토색 굵은 테두리
      out.push(`<rect x="${p.x}" y="${p.y}" width="${p.w}" height="${p.h}" fill="${COLORS[k]}" fill-opacity="${k === 'outdoor' || k === 'front' ? 0.85 : 0.95}" stroke="${stroke}" stroke-width="${(fence ? 3 : 1) * px}"${dash} data-type="place" data-id="${p.id}"/>`);
    }
    for (const p of list) {
      const k = kindOf(p.id);
      const fs = (k === 'front' || k === 'room' || k === 'vehicle' ? 11 : 13) * px;
      let cx = p.x + p.w / 2;
      let cy = p.y + p.h / 2;
      const hasRooms = k === 'building' && S.layout.places.some((q) => S.places[q.id]?.parent === p.id);
      if (hasRooms) cy = p.y + 10 * px;
      const hasCar = k === 'front' && S.layout.places.some((q) => kindOf(q.id) === 'vehicle' && contains(p, q.x + q.w / 2, q.y + q.h / 2));
      if (hasCar) cy = p.y + 8 * px;  // 차 이름과 겹치지 않게
      const vertical = p.h > p.w * 2 && p.w * scale < 40;
      const rot = vertical ? ` transform="rotate(-90 ${cx} ${cy})"` : '';
      out.push(`<text class="lbl" x="${cx}" y="${cy}" font-size="${fs}"${rot}>${esc(shortLabel(p.id))}</text>`);
    }
  }
  if (S.result && S.linkMode !== 'off') {
    for (const l of visibleLinks()) {
      if (!l.path || !l.path.length) continue;
      const hl = S.hl === `${l.from}|${l.to}`;
      const w = (hl ? 4 : 1.5) * px;
      const col = hl ? '#ffe066' : COLORS.link;
      if (S.linkMode !== 'num') {
        const pts = l.path.map((q) => q.join(',')).join(' ');
        out.push(`<polyline points="${pts}" fill="none" stroke="${col}" stroke-width="${w}" stroke-dasharray="${hl ? 'none' : `${5 * px} ${4 * px}`}" stroke-linejoin="round" style="pointer-events:none"/>`);
      }
      const [mx, my] = pathMid(l.path);
      out.push(`<circle cx="${mx}" cy="${my}" r="${8 * px}" fill="${hl ? '#5a4a10' : '#1f3f55'}" stroke="${col}" stroke-width="${px}" style="pointer-events:none"/>`);
      out.push(`<text class="lbl" x="${mx}" y="${my}" font-size="${10 * px}">${l.minutes}</text>`);
    }
  }
  if (L.doors) {
    for (const d of S.layout.doors) {
      const s = doorSegment(d);
      if (!s) continue;
      const dash = d.opening ? ` stroke-dasharray="${3 * px} ${2 * px}"` : '';
      out.push(`<line x1="${s[0]}" y1="${s[1]}" x2="${s[2]}" y2="${s[3]}" stroke="${COLORS.door}" stroke-width="${5 * px}"${dash}/>`);
      out.push(`<line x1="${s[0]}" y1="${s[1]}" x2="${s[2]}" y2="${s[3]}" stroke="transparent" stroke-width="${12 * px}" data-type="door" data-id="${d.id}"/>`);
    }
  }
  if (L.spots) {
    for (const s of S.layout.spots) {
      const c = s.name === 'entry' ? '#ffffff' : s.name.startsWith('i_') ? '#f2d14b'
        : s.name.startsWith('bed_') ? '#b689f0' : s.name.startsWith('seat_') ? '#4fd1c1' : '#5aa9f5';
      const st = spotKnown(s) ? '#111' : '#e5645a';  // spot.csv에 없는 이름 = 빨간 테두리
      out.push(`<circle cx="${s.x}" cy="${s.y}" r="${5 * px}" fill="${c}" stroke="${st}" stroke-width="${(spotKnown(s) ? 1 : 3) * px}" data-type="spot" data-id="${s.id}"/>`);
      if (scale >= 6) out.push(`<text class="spot-lbl" x="${s.x + 7 * px}" y="${s.y + 4 * px}" font-size="${10 * px}">${esc(s.name)}</text>`);
    }
  }
  if (L.missing) {
    // 빠진 것 강조: 주황 테두리 + 개수 배지 (문 없음 = 「문」, 안 찍은 spot = 「○n」)
    for (const p of list) {
      if (!S.places[p.id]) continue;
      const g = progressOf(p.id);
      if (!g.todo) continue;
      out.push(`<rect x="${p.x}" y="${p.y}" width="${p.w}" height="${p.h}" fill="none" stroke="#ff8c2a" stroke-width="${3 * px}" stroke-dasharray="${6 * px} ${3 * px}" style="pointer-events:none"/>`);
      const label = [g.door === false ? '문' : '', g.missing.length ? `○${g.missing.length}` : ''].filter(Boolean).join(' ');
      const w = (label.length * 7 + 10) * px, h = 14 * px;
      const bx = p.x + p.w - w - 2 * px, by = p.y + 2 * px;
      out.push(`<rect x="${bx}" y="${by}" width="${w}" height="${h}" rx="${3 * px}" fill="#ff8c2a" style="pointer-events:none"/>`);
      out.push(`<text x="${bx + w / 2}" y="${by + h / 2}" font-size="${10 * px}" fill="#1b1000" text-anchor="middle" dominant-baseline="middle" style="pointer-events:none">${esc(label)}</text>`);
    }
  }
  renderSelection(out, px);
  if (S.drag && S.drag.preview) {
    const r = S.drag.preview;
    out.push(`<rect class="preview" x="${r.x}" y="${r.y}" width="${r.w}" height="${r.h}" stroke-width="${2 * px}"/>`);
  }
  if (S.drag && S.drag.doorPreview) {
    const s = S.drag.doorPreview;
    out.push(`<line x1="${s[0]}" y1="${s[1]}" x2="${s[2]}" y2="${s[3]}" stroke="#4fe0ff" stroke-width="${6 * px}" style="pointer-events:none"/>`);
  }
  world.setAttribute('transform', `translate(${ox} ${oy}) scale(${scale})`);
  world.innerHTML = out.join('');
  $('#zoom').textContent = `${Math.round(scale / 8 * 100)}%`;
}

/** 선택 테두리와 손잡이 */
function renderSelection(out, px) {
  if (!S.sel) return;
  const o = findSel(S.sel);
  if (!o) return;
  const hs = 6 * px;
  if (S.sel.type === 'place' || S.sel.type === 'road') {
    const r = /** @type {Rect} */ (o);
    out.push(`<rect class="sel-outline" x="${r.x}" y="${r.y}" width="${r.w}" height="${r.h}" stroke-width="${2 * px}"/>`);
    const xs = [r.x, r.x + r.w / 2, r.x + r.w];
    const ys = [r.y, r.y + r.h / 2, r.y + r.h];
    const names = [['nw', 'n', 'ne'], ['w', '', 'e'], ['sw', 's', 'se']];
    for (let j = 0; j < 3; j++) {
      for (let i = 0; i < 3; i++) {
        const h = names[j][i];
        if (!h) continue;
        out.push(`<rect class="handle" x="${xs[i] - hs / 2}" y="${ys[j] - hs / 2}" width="${hs}" height="${hs}" stroke-width="${px}" data-handle="${h}"/>`);
      }
    }
  } else if (S.sel.type === 'door') {
    const s = doorSegment(/** @type {Door} */ (o));
    if (!s) return;
    out.push(`<line x1="${s[0]}" y1="${s[1]}" x2="${s[2]}" y2="${s[3]}" stroke="#4fe0ff" stroke-width="${2 * px}" style="pointer-events:none"/>`);
    // 문 양 끝 손잡이 (작은 원, 테두리는 화면 1px)
    const r = 4 * px;
    out.push(`<circle class="handle" cx="${s[0]}" cy="${s[1]}" r="${r}" stroke-width="${px}" data-handle="d0"/>`);
    out.push(`<circle class="handle" cx="${s[2]}" cy="${s[3]}" r="${r}" stroke-width="${px}" data-handle="d1"/>`);
  } else {
    const s = /** @type {Spot} */ (o);
    out.push(`<circle class="sel-outline" cx="${s.x}" cy="${s.y}" r="${8 * px}" stroke-width="${2 * px}"/>`);
  }
}

function renderPlaceList() {
  const filter = /** @type {HTMLInputElement} */ ($('#place-filter')).value.trim().toLowerCase();
  const drawn = new Set(S.layout.places.map((p) => p.id));
  const html = [];
  let total = 0;
  let done = 0;
  for (const g of S.groups) {
    const all = g.ids.filter((id) => !filter || id.includes(filter) || (S.places[id]?.name || '').toLowerCase().includes(filter));
    const ids = all.filter((id) => matchShow(progressOf(id)));
    if (!ids.length) continue;
    const n = all.filter((id) => drawn.has(id)).length;
    const miss = all.reduce((a, id) => a + progressOf(id).missing.length, 0);
    total += all.length;
    done += n;
    const open = filter || S.listShow !== 'all' || ids.some((id) => S.sel?.id === id || S.pending === id) || g.open ? ' open' : '';
    html.push(`<details class="group" data-group="${esc(g.title)}"${open}><summary>${esc(g.title)} <small>${n}/${all.length}${miss ? ` · <span class="warn">spot ${miss}</span>` : ''}</small></summary>`);
    for (const id of ids) {
      const p = S.places[id];
      const cls = ['prow', drawn.has(id) ? 'drawn' : '', p.kind === 'room' || p.kind === 'vehicle' ? 'room' : '',
        S.sel?.type === 'place' && S.sel.id === id ? 'sel' : '', S.pending === id ? 'pending' : ''].join(' ');
      html.push(`<div class="${cls}" data-pid="${id}"><span class="dot"></span>${esc(p.name)}${badgesOf(progressOf(id))}<span class="pid">${id}</span></div>`);
    }
    html.push('</details>');
  }
  if (!html.length) html.push(`<p class="muted">${S.listShow === 'all' ? '맞는 장소가 없음' : '빠진 것 없음 ✓'}</p>`);
  $('#place-list').innerHTML = html.join('');
  $('#place-count').textContent = `${done}/${total} 그림`;
}

function renderProps() {
  const box = $('#props');
  if (!S.sel) {
    box.innerHTML = S.pending
      ? `<p>그릴 장소: <b>${esc(S.places[S.pending]?.name || S.pending)}</b> — 캔버스에서 끌어서 사각형</p>`
      : '<p class="muted">선택한 것이 없음</p>';
    return;
  }
  const o = findSel(S.sel);
  if (!o) { box.innerHTML = ''; return; }
  const num = (k, v, step = 0.5) => `<label><span>${k}</span><input type="number" step="${step}" data-f="${k}" value="${round2(v)}"></label>`;
  const rectFields = (r) => `<div class="row4">${num('x', r.x)}${num('y', r.y)}${num('w', r.w)}${num('h', r.h)}</div>`;
  let html = '';
  if (S.sel.type === 'place') {
    const p = S.places[o.id];
    const doors = S.layout.doors.filter((d) => d.place === o.id).length;
    html = `<p><b>${esc(p?.name || o.id)}</b> <span class="kv">${o.id}</span></p>
      <p class="kv">종류 ${p?.kind || '?'} · parent ${p?.parent || '-'} · 문 ${doors}</p>
      ${rectFields(o)}${spotChips(o.id)}`;
    if (!p) html += '<p class="msg">place.csv에 없는 장소</p>';
    if (p && p.kind !== 'outdoor' && !doors) html += '<p class="msg">문이 없음 (W4)</p>';
    if (p && canFence(o.id)) {
      html += doors
        ? `<p class="kv">울타리 (입구 ${doors}개) — 입구로만 드나듦 (W3a)</p>`
        : '<p class="kv">열린 야외 — 선택한 채 문 도구로 면에 입구를 그리면 울타리가 됨 (W3a)</p>';
    }
    if (p && p.kind === 'outdoor' && !canFence(o.id) && doors) html += '<p class="msg">(건물)앞에는 입구를 그리지 않음 — 무시됨 (W3f)</p>';
  } else if (S.sel.type === 'road') {
    html = `<p><b>길</b> <span class="kv">${o.id}</span></p>${rectFields(o)}`;
  } else if (S.sel.type === 'door') {
    const d = /** @type {Door} */ (o);
    const side = { N: '위', E: '오른쪽', S: '아래', W: '왼쪽' }[d.side];
    const gate = S.places[d.place]?.kind === 'outdoor';
    html = `<p><b>${gate ? '입구 (울타리)' : '문'}</b> <span class="kv">${d.id} · ${esc(S.places[d.place]?.name || d.place)} · ${side} 면</span></p>
      <div class="row4">${num('offset', d.offset, DOOR_SNAP)}${num('width', d.width, DOOR_SNAP)}</div>
      <label><span>문짝 없음</span><input type="checkbox" data-f="opening" ${d.opening ? 'checked' : ''}></label>
      <label><span>이름</span><input type="text" data-f="door_name" value="${esc(d.name || '')}" placeholder="비우면 너머 장소 id"></label>
      <p class="kv">문 앞 spot = <code>door_{이름}</code> — 너머가 같은 문이 둘 이상이거나 울타리 입구일 때만 (SP17)</p>
      <p class="kv">문짝 없음 = 열린 통로 (벽 없이 공간만 나눔, 이 장소는 잠글 수 없음 RM8)</p>
      <div class="buttons"><button id="btn-fullside" title="parent와 맞닿은 길이만큼 (parent가 야외·안 그림이면 면 전체)">면 전체</button></div>`;
  } else {
    const s = /** @type {Spot} */ (o);
    const kind = s.name.startsWith('i_') ? '아이템 spot (ItemSpots)' : '캐릭터 spot (Spots)';
    const err = spotProblems(s);
    const def = spotDef(s.place, s.name);
    const opts = spotNamesOf(s.place).map((n) => {
      const used = n !== s.name && placedSpot(s.place, n);
      return `<option value="${esc(n)}"${n === s.name ? ' selected' : ''}${used ? ' disabled' : ''}>${esc(n)}${used ? ' (찍음)' : ''}</option>`;
    });
    if (!spotKnown(s)) opts.push(`<option value="${esc(s.name)}" selected>${esc(s.name)} (새 이름 — 저장할 때 spot.csv에 추가)</option>`);
    opts.push('<option value="__new">새 이름 입력…</option>');
    html = `<p><b>spot</b> <span class="kv">${s.id} · ${esc(S.places[s.place]?.name || s.place)} · ${kind}</span></p>
      <label><span>이름</span><select data-f="name">${opts.join('')}</select></label>
      <p class="kv">${def ? `spot.csv: 하위 slot ${def.slots || 0} · 기본 동작 ${esc(def.anim || '-')}${def._note ? ` · ${esc(def._note)}` : ''}` : SPOT_IMPLICIT.includes(s.name) ? '모든 장소에 있는 spot (spot.csv에 안 적음)' : 'spot.csv에 아직 없음'}</p>
      <div class="row4">${num('x', s.x)}${num('y', s.y)}</div>
      ${err.map((e) => `<p class="msg">${esc(e)}</p>`).join('')}
      <p class="kv">예약: entry · i_entry · i_… (아이템) · bed_… (침대) · seat_… (의자) · door_… (문 앞 — 문에서 자동, 찍지 않음 SP17)</p>`;
  }
  html += '<div class="buttons"><button id="btn-del">지우기 (Del)</button></div>';
  box.innerHTML = html;
}

/** 장소 속성: 있어야 할 spot과 위치를 찍었는지. 안 찍은 것을 누르면 spot 도구로 바로 찍기 */
function spotChips(pid) {
  const names = spotNamesOf(pid);
  const extra = S.layout.spots.filter((s) => s.place === pid && !names.includes(s.name)).map((s) => s.name);
  const chip = (n) => {
    const done = !!placedSpot(pid, n);
    const pend = S.pendingSpot && S.pendingSpot.place === pid && S.pendingSpot.name === n;
    return `<button class="chip${done ? ' done' : ''}${pend ? ' active' : ''}" data-spot-place="${esc(pid)}" data-spot-name="${esc(n)}" title="${done ? '찍음 — 누르면 선택' : '안 찍음 — 누르고 장소 안을 클릭'}">${done ? '✓' : '○'} ${esc(n)}</button>`;
  };
  const left = names.filter((n) => !placedSpot(pid, n)).length;
  return `<div class="chips"><span class="kv">spot ${names.length - left}/${names.length}${left ? ` · 안 찍음 ${left}` : ''}</span>
    ${names.map(chip).join('')}${extra.map((n) => `<span class="chip new" title="spot.csv에 없음">+ ${esc(n)}</span>`).join('')}</div>`;
}

/** spot 이름 규칙 (SP10·SP11·SP9) */
function spotProblems(s) {
  const out = [];
  if (!SPOT_NAME.test(s.name)) out.push('이름은 영어 소문자 snake_case (SP10)');
  if (s.name.startsWith(`${s.place}_`)) out.push('장소 이름을 붙이지 않음 (SP10)');
  if (s.name.startsWith('door_')) out.push('door_는 문에서 자동으로 생김 — spot으로 찍지 않음 (SP17)');
  if (S.layout.spots.some((o) => o !== s && o.place === s.place && o.name === s.name)) out.push('같은 장소에 같은 이름이 있음 (SP11)');
  if (!spotKnown(s)) out.push('spot.csv에 없음 — 저장할 때 추가할지 물음 (SP2)');
  const r = rectOf(s.place);
  if (r && !contains(r, s.x, s.y)) out.push('장소 사각형 밖');
  return out;
}

/** 빠른 검사 (편집기 안) + 마지막 서버 계산 결과 */
function localIssues() {
  const out = [];
  const drawn = new Set(S.layout.places.map((p) => p.id));
  for (const p of S.layout.places) {
    const info = S.places[p.id];
    if (!info) { out.push({ level: 'error', msg: `${p.id}: place.csv에 없는 장소`, ids: [p.id] }); continue; }
    if (info.kind !== 'outdoor' && !S.layout.doors.some((d) => d.place === p.id)) {
      out.push({ level: 'warn', msg: `${p.id}: 문 없음`, ids: [p.id] });
    }
  }
  for (const s of S.layout.spots) {
    for (const e of spotProblems(s)) out.push({ level: 'warn', msg: `${s.place}/${s.name}: ${e}`, ids: [s.place], spot: s.id });
  }
  const undrawn = Object.keys(S.places).filter((id) => !drawn.has(id));
  if (undrawn.length) out.push({ level: 'info', msg: `아직 그리지 않은 장소 ${undrawn.length}곳`, ids: undrawn.slice(0, 1) });
  return out;
}

/** 지금 보기 방식으로 그릴 연결 */
function visibleLinks() {
  if (!S.result) return [];
  const all = S.result.result.links;
  if (S.linkMode === 'sel') {
    const pid = S.sel && S.sel.type === 'place' ? S.sel.id : null;
    return all.filter((l) => (pid && (l.from === pid || l.to === pid)) || S.hl === `${l.from}|${l.to}`);
  }
  return all.filter((l) => !l.parent || S.hl === `${l.from}|${l.to}`);
}

/** 꺾은선 길이의 가운데 점 */
function pathMid(pts) {
  const seg = [];
  for (let i = 0; i < pts.length - 1; i++) seg.push(Math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]));
  let half = seg.reduce((a, b) => a + b, 0) / 2;
  for (let i = 0; i < seg.length; i++) {
    if (half <= seg[i] && seg[i] > 0) {
      const f = half / seg[i];
      return [pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f];
    }
    half -= seg[i];
  }
  return pts[pts.length - 1];
}

function renderLinks() {
  const box = $('#links');
  if (!S.result) {
    box.innerHTML = '<p class="muted">[연결 계산]을 누르면 목록이 나옴</p>';
    $('#link-count').textContent = '';
    return;
  }
  const pid = S.sel && S.sel.type === 'place' ? S.sel.id : null;
  let list = S.result.result.links;
  if (pid) list = list.filter((l) => l.from === pid || l.to === pid);
  const name = (id) => esc(S.places[id]?.name || id);
  $('#link-count').textContent = pid ? `${name(pid)} · ${list.length}개` : `전체 ${list.length}개 (장소를 고르면 그 장소만)`;
  box.innerHTML = list.map((l) => {
    const key = `${l.from}|${l.to}`;
    const cls = ['link', S.hl === key ? 'hl' : '', l.parent ? 'parent' : ''].join(' ');
    return `<div class="${cls}" data-key="${esc(key)}">${name(l.from)} ↔ ${name(l.to)}${l.opening ? ' (통로)' : ''}<span class="m">${l.minutes}분 · ${l.meters} m</span></div>`;
  }).join('') || '<p class="muted">연결 없음</p>';
}

function renderIssues() {
  const list = S.result ? S.result.result.issues.filter((i) => !(i.level === 'info' && i.msg.endsWith('아직 그리지 않음')))
    : localIssues();
  const errs = list.filter((i) => i.level === 'error').length;
  const warns = list.filter((i) => i.level === 'warn').length;
  $('#issue-count').textContent = `${S.result ? '계산 결과' : '빠른 검사'} · 오류 ${errs} · 경고 ${warns}`;
  $('#issues').innerHTML = list.length
    ? list.map((i, n) => `<div class="issue ${i.level}" data-n="${n}">${esc(i.msg)}</div>`).join('')
    : '<p class="muted">문제 없음</p>';
  $('#issues').dataset.src = JSON.stringify(list.map((i) => ({ ids: i.ids, spot: i.spot })));
}

function updateStatus() {
  const hints = {
    select: '클릭 = 선택 · 끌기 = 이동 (건물은 안의 방·spot도 함께) · 손잡이 = 크기 · 화면 이동 = 휠/스페이스+끌기 · 확대 = Ctrl+휠/핀치',
    place: S.pending ? `「${S.places[S.pending]?.name}」 사각형을 끌어서 그리기` : '오른쪽 목록에서 그릴 장소를 먼저 고르세요',
    road: '끌어서 길 사각형 그리기 — 길·(건물)앞·야외만 걸을 수 있음 (W1)',
    door: S.sel && S.sel.type === 'place'
      ? `「${S.places[S.sel.id]?.name || S.sel.id}」의 가장자리에만 문을 냄 — 끌기 = 폭, 클릭 = 1 m (다른 장소: 선택 도구로 고르기 · Esc = 선택 해제)`
      : '건물·방·차의 가장자리를 따라 끌기 (클릭 = 1 m 문). 먼저 장소를 선택해 두면 그 장소에만 문이 생김',
    spot: '장소 안을 클릭 — entry · i_entry · spot.csv 순서로 안 찍은 이름이 붙음 (장소 속성의 ○ 버튼으로 골라 찍기)',
  };
  $('#st-tool').textContent = hints[S.tool];
  $('#hint').textContent = S.tool === 'place' && !S.pending ? hints.place : '';
  const t = progressTotal();
  const pr = $('#st-progress');
  pr.textContent = `장소 ${t.drawn}/${t.places} · 문 ${t.doorOk}/${t.doorNeed} · spot ${t.spotOk}/${t.spots}`;
  pr.classList.toggle('todo', t.drawn < t.places || t.doorOk < t.doorNeed || t.spotOk < t.spots);
  const st = $('#st-save');
  st.textContent = S.dirty ? '저장 안 됨 (Ctrl+S)' : '저장됨';
  st.classList.toggle('dirty', S.dirty);
  document.title = `${S.dirty ? '* ' : ''}배치 편집기 — 마을 레이아웃 (임시)`;
  document.querySelectorAll('[data-tool]').forEach((b) => b.classList.toggle('active', b.getAttribute('data-tool') === S.tool));
  /** @type {HTMLButtonElement} */ ($('#btn-undo')).disabled = !S.undo.length;
  /** @type {HTMLButtonElement} */ ($('#btn-redo')).disabled = !S.redo.length;
}

// ───────────────────────── 보기 (확대·이동) ─────────────────────────

function fitView() {
  const rs = [...S.layout.places, ...S.layout.roads];
  if (!rs.length) return;
  const minx = Math.min(...rs.map((r) => r.x)) - 4;
  const miny = Math.min(...rs.map((r) => r.y)) - 4;
  const maxx = Math.max(...rs.map((r) => r.x + r.w)) + 4;
  const maxy = Math.max(...rs.map((r) => r.y + r.h)) + 4;
  const b = svg.getBoundingClientRect();
  const scale = Math.min(b.width / (maxx - minx), b.height / (maxy - miny));
  S.view = { scale, ox: -minx * scale + (b.width - (maxx - minx) * scale) / 2, oy: -miny * scale + (b.height - (maxy - miny) * scale) / 2 };
  renderWorld();
}

function centerOn(r) {
  const b = svg.getBoundingClientRect();
  S.view.ox = b.width / 2 - (r.x + r.w / 2) * S.view.scale;
  S.view.oy = b.height / 2 - (r.y + r.h / 2) * S.view.scale;
}

// 휠·두 손가락 = 이동 / Ctrl·Cmd + 휠 또는 핀치 = 확대
svg.addEventListener('wheel', (ev) => {
  ev.preventDefault();
  if (!ev.ctrlKey && !ev.metaKey) {
    S.view.ox -= ev.deltaX;
    S.view.oy -= ev.deltaY;
    renderWorld();
    return;
  }
  const b = svg.getBoundingClientRect();
  const mx = ev.clientX - b.left;
  const my = ev.clientY - b.top;
  const f = Math.exp(-ev.deltaY * 0.01);
  const scale = Math.min(Math.max(S.view.scale * f, 1), 120);
  S.view.ox = mx - (mx - S.view.ox) * (scale / S.view.scale);
  S.view.oy = my - (my - S.view.oy) * (scale / S.view.scale);
  S.view.scale = scale;
  renderWorld();
}, { passive: false });

// ───────────────────────── 맞히기 (hit test) ─────────────────────────

/** 점 (x, y)에서 가장 작은 장소 */
function placeAt(x, y, filter = () => true) {
  let best = null;
  for (const p of S.layout.places) {
    if (contains(p, x, y) && filter(p) && (!best || p.w * p.h < best.w * best.h)) best = p;
  }
  return best;
}

/** 울타리를 칠 수 있는 야외 장소 (W3a·W3f): (건물)앞이 아닌 야외 */
function canFence(pid) {
  return S.places[pid]?.kind === 'outdoor' && !pid.endsWith('_front');
}

/** 입구가 있는 울타리 야외인가 */
function isFenced(pid) {
  return canFence(pid) && S.layout.doors.some((d) => d.place === pid);
}

/** 문 도구: 점 근처의 장소 가장자리 (건물·방·차, 선택한 야외는 입구). 장소가 선택돼 있으면 그 장소의 면만 */
function edgeAt(x, y) {
  const tol = 8 / S.view.scale;
  let best = null;
  const only = S.sel && S.sel.type === 'place' ? S.sel.id : null;
  for (const p of S.layout.places) {
    if (only && p.id !== only) continue;
    // 야외는 선택해 둔 경우에만 입구를 그림 (건물 문 그릴 때 방해하지 않게)
    if (S.places[p.id]?.kind === 'outdoor' && !(only === p.id && canFence(p.id))) continue;
    const cand = [
      { side: 'N', d: Math.abs(y - p.y), t: x - p.x, len: p.w, ok: x >= p.x - tol && x <= p.x + p.w + tol },
      { side: 'S', d: Math.abs(y - (p.y + p.h)), t: x - p.x, len: p.w, ok: x >= p.x - tol && x <= p.x + p.w + tol },
      { side: 'W', d: Math.abs(x - p.x), t: y - p.y, len: p.h, ok: y >= p.y - tol && y <= p.y + p.h + tol },
      { side: 'E', d: Math.abs(x - (p.x + p.w)), t: y - p.y, len: p.h, ok: y >= p.y - tol && y <= p.y + p.h + tol },
    ];
    for (const c of cand) {
      if (!c.ok || c.d > tol) continue;
      const score = c.d + (p.w * p.h) * 1e-6;  // 같은 거리면 작은 장소
      if (!best || score < best.score) best = { place: p.id, side: c.side, t: Math.min(Math.max(c.t, 0), c.len), len: c.len, score };
    }
  }
  return best;
}

// ───────────────────────── 마우스 ─────────────────────────

svg.addEventListener('pointerdown', (ev) => {
  const w = toWorld(ev);
  const target = /** @type {Element} */ (ev.target);
  ev.preventDefault();  // 끌 때 글자가 선택되지 않게
  svg.setPointerCapture(ev.pointerId);
  if (ev.button === 1 || ev.button === 2 || S.space) {
    S.drag = { mode: 'pan', sx: ev.clientX, sy: ev.clientY, ox: S.view.ox, oy: S.view.oy };
    svg.classList.add('panning');
    return;
  }
  if (ev.button !== 0) return;
  const handle = target.getAttribute('data-handle');
  const type = target.getAttribute('data-type');
  const id = target.getAttribute('data-id');

  if (S.tool === 'select') {
    if (handle && S.sel) {
      snapshot();
      S.drag = { mode: 'handle', handle, start: w, orig: JSON.parse(JSON.stringify(findSel(S.sel))) };
      return;
    }
    if (type && id) {
      S.sel = { type: /** @type {any} */ (type), id };
      snapshot();
      S.drag = { mode: 'move', start: w, moved: false, orig: captureMove(S.sel) };
      renderAll();
      return;
    }
    S.sel = null;
    renderAll();
    return;
  }
  if (S.tool === 'place' || S.tool === 'road') {
    if (S.tool === 'place' && !S.pending) { flash('오른쪽 목록에서 그릴 장소를 먼저 고르세요'); return; }
    const x = snap(w.x), y = snap(w.y);
    S.drag = { mode: 'rect', x0: x, y0: y, preview: { x, y, w: 0, h: 0 } };
    return;
  }
  if (S.tool === 'door') {
    const e = edgeAt(w.x, w.y);
    if (!e) {
      const only = S.sel && S.sel.type === 'place' ? S.places[S.sel.id]?.name : null;
      flash(only ? `선택한 「${only}」의 가장자리를 눌러 주세요 (Esc = 선택 해제)` : '건물·방·차의 가장자리를 눌러 주세요');
      return;
    }
    S.drag = { mode: 'door', edge: e, t0: snap(e.t, DOOR_SNAP), t1: snap(e.t, DOOR_SNAP) };
    S.drag.doorPreview = previewDoor(S.drag);
    renderWorld();
    return;
  }
  if (S.tool === 'spot') {
    // 고른 spot이 있으면 그 장소 안에 찍음, 없으면 누른 곳의 가장 작은 장소에 안 찍은 이름 순서대로
    const pend = S.pendingSpot;
    const pr = pend ? rectOf(pend.place) : null;
    const p = pr && contains(pr, w.x, w.y) ? pr : pend ? null : placeAt(w.x, w.y);
    if (!p) { flash(pend ? `「${S.places[pend.place]?.name || pend.place}」 안을 눌러 주세요` : '장소 안을 눌러 주세요'); return; }
    snapshot();
    const names = new Set(S.layout.spots.filter((s) => s.place === p.id).map((s) => s.name));
    const name = pend && pend.place === p.id && !names.has(pend.name) ? pend.name
      : spotNamesOf(p.id).find((n) => !names.has(n)) || newSpotName(names);
    const s = { id: newId('spot'), place: p.id, name, x: snap(w.x, 0.25), y: snap(w.y, 0.25) };
    S.layout.spots.push(s);
    S.pendingSpot = null;
    S.sel = { type: 'spot', id: s.id };
    markDirty();
    renderAll();
    if (!spotKnown(s)) flash(`${p.id}: spot.csv의 spot을 다 찍어서 새 이름 ${name} — 속성에서 이름을 고르거나 바꾸세요`);
  }
});

function newSpotName(names) {
  let n = 1;
  while (names.has(`spot_${n}`)) n++;
  return `spot_${n}`;
}

function previewDoor(dr) {
  const r = rectOf(dr.edge.place);
  const a = Math.min(dr.t0, dr.t1), b = Math.max(dr.t0, dr.t1);
  const d = { id: '', place: dr.edge.place, side: dr.edge.side, offset: a, width: Math.max(b - a, DOOR_SNAP) };
  return r ? doorSegment(d) : null;
}

/** 이동 시작 때 원래 위치 기록 (건물이면 안의 방·spot까지) */
function captureMove(sel) {
  const o = findSel(sel);
  if (!o) return null;
  if (sel.type === 'place') {
    const r = /** @type {Rect} */ (o);
    const inner = S.layout.places.filter((p) => p.id !== o.id && inside(p, r) && S.places[o.id]?.kind !== 'outdoor');
    const ids = new Set([o.id, ...inner.map((p) => p.id)]);
    return {
      rects: [o, ...inner].map((p) => ({ p, x: p.x, y: p.y })),
      spots: S.layout.spots.filter((s) => ids.has(s.place)).map((s) => ({ s, x: s.x, y: s.y })),
    };
  }
  if (sel.type === 'road') return { rects: [{ p: o, x: o.x, y: o.y }], spots: [] };
  if (sel.type === 'spot') return { spot: { x: o.x, y: o.y } };
  return { door: { offset: o.offset } };
}

svg.addEventListener('pointermove', (ev) => {
  const w = toWorld(ev);
  S.cursor = w;
  $('#st-pos').textContent = `x ${w.x.toFixed(1)} · y ${w.y.toFixed(1)} m`;
  const dr = S.drag;
  if (!dr) return;
  if (dr.mode === 'pan') {
    S.view.ox = dr.ox + ev.clientX - dr.sx;
    S.view.oy = dr.oy + ev.clientY - dr.sy;
    renderWorld();
    return;
  }
  if (dr.mode === 'rect') {
    const x = snap(w.x), y = snap(w.y);
    dr.preview = { x: Math.min(dr.x0, x), y: Math.min(dr.y0, y), w: Math.abs(x - dr.x0), h: Math.abs(y - dr.y0) };
    renderWorld();
    return;
  }
  if (dr.mode === 'door') {
    const r = rectOf(dr.edge.place);
    if (!r) return;
    const t = dr.edge.side === 'N' || dr.edge.side === 'S' ? w.x - r.x : w.y - r.y;
    dr.t1 = snap(Math.min(Math.max(t, 0), dr.edge.len), DOOR_SNAP);
    dr.doorPreview = previewDoor(dr);
    renderWorld();
    return;
  }
  if (dr.mode === 'move' && dr.orig) {
    const dx = snap(w.x - dr.start.x), dy = snap(w.y - dr.start.y);
    if (dx || dy) dr.moved = true;
    const o = findSel(/** @type {Selection} */ (S.sel));
    if (dr.orig.rects) {
      for (const it of dr.orig.rects) { it.p.x = it.x + dx; it.p.y = it.y + dy; }
      for (const it of dr.orig.spots) { it.s.x = it.x + dx; it.s.y = it.y + dy; }
    } else if (dr.orig.spot) {
      o.x = snap(dr.orig.spot.x + (w.x - dr.start.x), 0.25);
      o.y = snap(dr.orig.spot.y + (w.y - dr.start.y), 0.25);
    } else if (dr.orig.door) {
      const d = /** @type {Door} */ (o);
      const delta = d.side === 'N' || d.side === 'S' ? w.x - dr.start.x : w.y - dr.start.y;
      d.offset = snap(dr.orig.door.offset + delta, DOOR_SNAP);
      clampDoor(d);
    }
    renderWorld();
    return;
  }
  if (dr.mode === 'handle') {
    const o = findSel(/** @type {Selection} */ (S.sel));
    if (S.sel.type === 'door') {
      const d = /** @type {Door} */ (o);
      const r = rectOf(d.place);
      const t = snap(d.side === 'N' || d.side === 'S' ? w.x - r.x : w.y - r.y, DOOR_SNAP);
      const a = dr.orig.offset, b = dr.orig.offset + dr.orig.width;
      if (dr.handle === 'd0') { d.offset = Math.min(t, b - DOOR_SNAP); d.width = b - d.offset; }
      else { d.offset = a; d.width = Math.max(t - a, DOOR_SNAP); }
      clampDoor(d);
    } else {
      const r = /** @type {Rect} */ (o);
      const g = dr.orig;
      let x1 = g.x, y1 = g.y, x2 = g.x + g.w, y2 = g.y + g.h;
      const px = snap(w.x), py = snap(w.y);
      if (dr.handle.includes('w')) x1 = Math.min(px, x2 - MIN_SIZE);
      if (dr.handle.includes('e')) x2 = Math.max(px, x1 + MIN_SIZE);
      if (dr.handle.includes('n')) y1 = Math.min(py, y2 - MIN_SIZE);
      if (dr.handle.includes('s')) y2 = Math.max(py, y1 + MIN_SIZE);
      Object.assign(r, { x: x1, y: y1, w: x2 - x1, h: y2 - y1 });
      if (S.sel.type === 'place') S.layout.doors.filter((d) => d.place === r.id).forEach(clampDoor);
    }
    renderWorld();
  }
});

svg.addEventListener('pointerup', () => {
  const dr = S.drag;
  S.drag = null;
  svg.classList.remove('panning');
  if (!dr) return;
  if (dr.mode === 'rect') {
    const r = dr.preview;
    if (r.w >= MIN_SIZE && r.h >= MIN_SIZE) {
      snapshot();
      if (S.tool === 'place' && S.pending) {
        S.layout.places.push({ id: S.pending, ...r });
        S.sel = { type: 'place', id: S.pending };
        S.pending = null;
        setTool('select');
      } else if (S.tool === 'road') {
        const road = { id: newId('road'), ...r };
        S.layout.roads.push(road);
        S.sel = { type: 'road', id: road.id };
      }
      markDirty();
    }
    renderAll();
    return;
  }
  if (dr.mode === 'door') {
    snapshot();
    let a = Math.min(dr.t0, dr.t1), b = Math.max(dr.t0, dr.t1);
    if (b - a < DOOR_SNAP) { a = dr.t0 - DOOR_DEFAULT / 2; b = a + DOOR_DEFAULT; }
    const d = { id: newId('door'), place: dr.edge.place, side: dr.edge.side, offset: a, width: b - a, opening: canFence(dr.edge.place) };  // 야외 입구는 문짝 없음이 기본 (W3b)
    clampDoor(d);
    S.layout.doors.push(d);
    // 장소를 골라 둔 상태였으면 그 장소 선택을 유지 (같은 장소에 문 연달아 내기). 아니면 새 문 선택
    if (!(S.sel && S.sel.type === 'place')) S.sel = { type: 'door', id: d.id };
    markDirty();
    renderAll();
    return;
  }
  if (dr.mode === 'move') {
    if (dr.moved) markDirty(); else S.undo.pop();  // 움직이지 않았으면 기록 취소
    renderAll();
    return;
  }
  if (dr.mode === 'handle') {
    markDirty();
    renderAll();
  }
});

svg.addEventListener('contextmenu', (ev) => ev.preventDefault());

// ───────────────────────── 오른쪽 패널 ─────────────────────────

$('#place-list').addEventListener('click', (ev) => {
  const row = /** @type {HTMLElement|null} */ (/** @type {Element} */ (ev.target).closest('[data-pid]'));
  if (!row) return;
  gotoPlace(/** @type {string} */ (row.dataset.pid));
});
$('#place-list').addEventListener('toggle', (ev) => {
  const d = /** @type {HTMLDetailsElement} */ (ev.target);
  const g = S.groups.find((x) => x.title === d.dataset.group);
  if (g) g.open = d.open;
}, true);
$('#place-filter').addEventListener('input', renderPlaceList);
$('#place-show').addEventListener('change', (ev) => {
  S.listShow = /** @type {HTMLSelectElement} */ (ev.target).value;
  renderPlaceList();
});

$('#props').addEventListener('change', (ev) => {
  const inp = /** @type {HTMLInputElement} */ (ev.target);
  const f = inp.dataset.f;
  if (!f || !S.sel) return;
  const o = findSel(S.sel);
  if (!o) return;
  snapshot();
  if (f === 'opening') o.opening = inp.checked;
  else if (f === 'door_name') {
    const v = inp.value.trim();
    if (v && !/^[a-z][a-z0-9_]*$/.test(v)) { alert('영어 소문자 snake_case'); renderProps(); return; }
    if (v && S.layout.doors.some((x) => x !== o && x.place === o.place && x.name === v)) { alert('같은 장소에 같은 이름의 문이 있음 (SP17-5)'); renderProps(); return; }
    if (v && (spotNamesOf(o.place).includes(`door_${v}`) || S.layout.spots.some((x) => x.place === o.place && x.name === `door_${v}`))) { alert(`door_${v}가 이 장소의 spot 이름과 겹침 (SP17-5)`); renderProps(); return; }
    if (v) o.name = v; else delete o.name;
  }
  else if (f === 'name') {
    let v = inp.value;
    if (v === '__new') {
      v = (prompt('새 spot 이름 (영어 소문자 snake_case, 장소 이름 붙이지 않음) — 저장할 때 spot.csv에 추가', '') || '').trim();
      if (!v) { renderProps(); return; }
      if (v.startsWith('door_')) { alert('door_는 문 앞 spot — 문에서 자동으로 생김 (SP17). 문 속성의 이름 칸을 쓰세요'); renderProps(); return; }
    }
    if (S.layout.spots.some((x) => x !== o && x.place === o.place && x.name === v)) { alert('같은 장소에 이미 찍은 이름입니다'); renderProps(); return; }
    o.name = v;
  }
  else {
    const v = Number(inp.value);
    if (Number.isNaN(v)) return;
    o[f] = f === 'w' || f === 'h' ? Math.max(v, MIN_SIZE) : v;
    if (S.sel.type === 'door') clampDoor(o);
    if (S.sel.type === 'place') S.layout.doors.filter((d) => d.place === o.id).forEach(clampDoor);
  }
  markDirty();
  renderAll();
});
$('#props').addEventListener('click', (ev) => {
  const bid = /** @type {Element} */ (ev.target).id;
  if (bid === 'btn-del') deleteSelection();
  if (bid === 'btn-fullside') fullSideDoor();
  const c = /** @type {HTMLElement|null} */ (/** @type {Element} */ (ev.target).closest('[data-spot-name]'));
  if (c) {
    startSpot(/** @type {string} */ (c.dataset.spotPlace), /** @type {string} */ (c.dataset.spotName));
  }
});

$('#links').addEventListener('click', (ev) => {
  const el = /** @type {HTMLElement|null} */ (/** @type {Element} */ (ev.target).closest('[data-key]'));
  if (!el || !S.result) return;
  const key = /** @type {string} */ (el.dataset.key);
  S.hl = S.hl === key ? null : key;
  const l = S.result.result.links.find((x) => `${x.from}|${x.to}` === key);
  if (S.hl && l && l.path?.length) {
    const xs = l.path.map((q) => q[0]), ys = l.path.map((q) => q[1]);
    centerOn({ x: Math.min(...xs), y: Math.min(...ys), w: Math.max(...xs) - Math.min(...xs), h: Math.max(...ys) - Math.min(...ys) });
  }
  renderWorld();
  renderLinks();
});
$('#link-mode').addEventListener('change', (ev) => {
  S.linkMode = /** @type {HTMLSelectElement} */ (ev.target).value;
  renderWorld();
});

$('#issues').addEventListener('click', (ev) => {
  const el = /** @type {HTMLElement|null} */ (/** @type {Element} */ (ev.target).closest('[data-n]'));
  if (!el) return;
  const src = JSON.parse($('#issues').dataset.src || '[]')[Number(el.dataset.n)];
  if (!src) return;
  if (src.spot) S.sel = { type: 'spot', id: src.spot };
  else if (src.ids?.length && rectOf(src.ids[0])) S.sel = { type: 'place', id: src.ids[0] };
  else if (src.ids?.length) { S.pending = src.ids[0]; setTool('place'); }
  const r = S.sel?.type === 'place' ? rectOf(S.sel.id) : null;
  if (r) centerOn(r);
  renderAll();
});

/** 선택한 문을 parent와 맞닿은 길이만큼 펼침 (parent가 야외거나 안 그렸으면 면 전체) */
function fullSideDoor() {
  if (!S.sel || S.sel.type !== 'door') return;
  const d = /** @type {Door} */ (findSel(S.sel));
  const r = rectOf(d.place);
  if (!d || !r) return;
  const par = S.places[d.place]?.parent;
  const q = par && S.places[par]?.kind !== 'outdoor' ? rectOf(par) : null;
  const horiz = d.side === 'N' || d.side === 'S';
  let a = 0;
  let b = sideLength(r, d.side);
  if (q) {
    const r0 = horiz ? r.x : r.y;
    const q0 = horiz ? q.x : q.y;
    const q1 = q0 + (horiz ? q.w : q.h);
    a = Math.max(a, q0 - r0);
    b = Math.min(b, q1 - r0);
    if (b - a < DOOR_SNAP) { flash('parent와 이 면이 맞닿지 않음 — 면 전체로 폄'); a = 0; b = sideLength(r, d.side); }
  }
  snapshot();
  d.offset = a;
  d.width = b - a;
  clampDoor(d);
  markDirty();
  renderAll();
}

function deleteSelection() {
  if (!S.sel) return;
  snapshot();
  const { type, id } = S.sel;
  if (type === 'place') {
    S.layout.places = S.layout.places.filter((p) => p.id !== id);
    S.layout.doors = S.layout.doors.filter((d) => d.place !== id);
    S.layout.spots = S.layout.spots.filter((s) => s.place !== id);
  } else if (type === 'road') S.layout.roads = S.layout.roads.filter((o) => o.id !== id);
  else if (type === 'door') S.layout.doors = S.layout.doors.filter((o) => o.id !== id);
  else S.layout.spots = S.layout.spots.filter((o) => o.id !== id);
  S.sel = null;
  markDirty();
  renderAll();
}

// ───────────────────────── 도구·키보드 ─────────────────────────

/** @param {string} t */
function setTool(t) {
  S.tool = t;
  if (t !== 'place') S.pending = null;
  if (t !== 'spot') S.pendingSpot = null;
  updateStatus();
}

document.querySelectorAll('[data-tool]').forEach((b) => b.addEventListener('click', () => {
  setTool(/** @type {string} */ (b.getAttribute('data-tool')));
  renderAll();
}));

window.addEventListener('keydown', (ev) => {
  const typing = /** @type {Element} */ (ev.target).matches('input, select, textarea');
  const mod = ev.metaKey || ev.ctrlKey;
  if (mod && ev.key.toLowerCase() === 's') { ev.preventDefault(); save(); return; }
  if (typing) return;
  if (mod && ev.key.toLowerCase() === 'z') { ev.preventDefault(); if (ev.shiftKey) redo(); else undo(); return; }
  if (mod && ev.key.toLowerCase() === 'y') { ev.preventDefault(); redo(); return; }
  if (mod) return;
  if (ev.key === ' ') { S.space = true; ev.preventDefault(); return; }
  if (ev.key === 'Delete' || ev.key === 'Backspace') { ev.preventDefault(); deleteSelection(); return; }
  if (ev.key === 'Escape') { S.pending = null; S.pendingSpot = null; S.sel = null; setTool('select'); renderAll(); return; }
  const k = ev.key.toLowerCase();
  const map = { v: 'select', p: 'place', r: 'road', d: 'door', s: 'spot' };
  if (map[k]) { setTool(map[k]); renderAll(); }
  if (k === 'f') fitView();
  if (k === 'o') showOverview();
});
window.addEventListener('keyup', (ev) => { if (ev.key === ' ') S.space = false; });

document.querySelectorAll('[data-layer]').forEach((el) => el.addEventListener('change', () => {
  const inp = /** @type {HTMLInputElement} */ (el);
  S.layers[/** @type {string} */ (inp.dataset.layer)] = inp.checked;
  if (inp.dataset.layer === 'bg' && S.layout.background) { S.layout.background.visible = inp.checked; }
  renderWorld();
}));
$('#bg-opacity').addEventListener('input', (ev) => {
  if (!S.layout.background) return;
  S.layout.background.opacity = Number(/** @type {HTMLInputElement} */ (ev.target).value);
  renderWorld();
});
$('#btn-undo').addEventListener('click', undo);
$('#btn-redo').addEventListener('click', redo);
$('#btn-fit').addEventListener('click', fitView);
$('#btn-reload').addEventListener('click', reloadPlaces);
$('#btn-save').addEventListener('click', save);
$('#btn-compute').addEventListener('click', () => compute(false));
$('#btn-write').addEventListener('click', () => compute(true));
window.addEventListener('beforeunload', (ev) => { if (S.dirty) { ev.preventDefault(); ev.returnValue = ''; } });
window.addEventListener('resize', renderWorld);

let flashTimer = 0;
/** @param {string} msg */
function flash(msg) {
  $('#hint').textContent = msg;
  clearTimeout(flashTimer);
  flashTimer = window.setTimeout(updateStatus, 2500);
}

// ───────────────────────── 서버 ─────────────────────────

/** @param {string} url @param {any} [body] */
async function api(url, body) {
  const res = await fetch(url, body === undefined ? {} : {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  const data = await res.json();
  if (!res.ok || data.error) throw new Error(data.error || res.statusText);
  return data;
}

/** 배치에 찍었지만 spot.csv에 없는 이름 → 확인을 받고 spot.csv에 추가. 취소해도 저장은 계속 */
async function syncNewSpots() {
  const seen = new Set();
  const fresh = S.layout.spots.filter((s) => {
    const k = `${s.place}/${s.name}`;
    if (spotKnown(s) || !S.places[s.place] || !SPOT_NAME.test(s.name) || seen.has(k)) return false;
    seen.add(k);
    return true;
  });
  if (!fresh.length) return;
  const rows = fresh.map((s) => `<tr><td>${esc(S.places[s.place].name)}</td><td>${esc(s.place)}</td><td>${esc(s.name)}</td></tr>`).join('');
  const ok = await confirmDialog(`spot.csv에 새 spot ${fresh.length}개를 추가할까요?`,
    `<p>배치에 찍었지만 csv_edited/spot.csv에 없는 이름입니다. 장소 묶음 자리에 넣고, 하위 slot·기본 동작·메모는 비워 둡니다 (이전 파일은 map/backup/). 취소하면 배치만 저장합니다.</p>
     <table><tr><th>장소</th><th>id</th><th>spot</th></tr>${rows}</table>`);
  if (!ok) return;
  const r = await api('/api/spots_add', { spots: fresh.map((s) => ({ place: s.place, name: s.name })) });
  S.spotDefs = r.spots;
  flash(`spot.csv에 ${r.added}개 추가함`);
}

async function save() {
  try {
    await syncNewSpots();
    const r = await api('/api/layout', S.layout);
    S.dirty = false;
    updateStatus();
    flash(`저장함 ${r.saved} — map/layout.json`);
  } catch (e) {
    alert(`저장 실패: ${e.message}`);
  }
}

/** @param {boolean} write */
async function compute(write) {
  $('#issue-count').textContent = '계산 중…';
  try {
    const r = await api('/api/compute', S.layout);
    S.result = r;
    renderAll();
    if (!write) { flash(`연결 ${r.result.links.length}개 · place_link 변경 ${r.changes.length}개`); return; }
    if (!r.changes.length) { flash('place_link에 바뀔 값이 없음'); return; }
    const errs = r.result.issues.filter((i) => i.level === 'error').length;
    const kind = { add: '추가', change: '변경', remove: '삭제' };
    const rows = r.changes.map((c) => `<tr><td>${kind[c.type]}</td><td>${esc(c.from)} ↔ ${esc(c.to)}</td><td>${c.old || '-'} → ${c.new || '-'}${c.fixed ? ` (확정값 ${c.fixed} 함께 삭제)` : ''}${c.why ? ` — ${esc(c.why)}` : ''}</td></tr>`).join('');
    const ok = await confirmDialog('csv_edited/place_link.csv에 쓸까요?',
      `${errs ? `<p class="msg">오류 ${errs}개가 있음 — 길이 안 이어진 연결은 기존 값을 그대로 둠</p>` : ''}
       <p>변경 ${r.changes.length}개 (배치도 함께 저장, 이전 place_link는 map/backup/에)</p>
       <table><tr><th></th><th>연결</th><th>분</th></tr>${rows}</table>`);
    if (!ok) return;
    await syncNewSpots();
    const w = await api('/api/write_links', S.layout);
    S.result = w;
    S.dirty = false;
    renderAll();
    flash('place_link.csv에 썼음 · town_map.svg/png 갱신');
  } catch (e) {
    alert(`계산 실패: ${e.message}`);
    renderIssues();
  }
}

/** 현황 창: 장소마다 그림 · 문 · spot. 장소·spot을 누르면 창을 닫고 그리로 감 */
function showOverview() {
  const dlg = /** @type {HTMLDialogElement} */ ($('#dlg'));
  const t = progressTotal();
  const yes = '<span class="ok">✓</span>', no = '<span class="ng">✗</span>';
  const body = [];
  body.push(`<p class="ov-sum">장소 <b>${t.drawn}/${t.places}</b> · 문 <b>${t.doorOk}/${t.doorNeed}</b> · spot <b>${t.spotOk}/${t.spots}</b>
    <label class="ov-only"><input type="checkbox" id="ov-only" ${S.overviewMissing ? 'checked' : ''}> 빠진 것만</label></p>`);
  body.push('<table class="ov"><tr><th>장소</th><th>그림</th><th>문</th><th>spot</th></tr>');
  let rows = 0;
  for (const g of S.groups) {
    const ids = g.ids.filter((id) => !S.overviewMissing || progressOf(id).todo);
    if (!ids.length) continue;
    body.push(`<tr class="ov-group"><td colspan="4">${esc(g.title)}</td></tr>`);
    for (const id of ids) {
      const pg = progressOf(id);
      const chips = pg.spots.map((n) => {
        const done = !pg.missing.includes(n);
        return `<button type="button" class="chip${done ? ' done' : ''}" data-ov-place="${esc(id)}" data-ov-spot="${esc(n)}">${done ? '✓' : '○'} ${esc(n)}</button>`;
      }).join('');
      body.push(`<tr><td><a href="#" data-ov-place="${esc(id)}">${esc(S.places[id].name)}</a> <small class="muted">${id}</small></td>
        <td>${pg.drawn ? yes : no}</td><td>${pg.door === null ? '<span class="muted">-</span>' : pg.door ? yes : no}</td><td class="ov-chips">${chips}</td></tr>`);
      rows++;
    }
  }
  body.push('</table>');
  if (!rows) body.push('<p>빠진 것 없음 ✓ — 모든 장소·문·spot이 있습니다</p>');
  $('#dlg-title').textContent = '현황 — 그림 · 문 · spot';
  $('#dlg-body').innerHTML = body.join('');
  const ok = $('#dlg-ok');
  ok.hidden = true;
  dlg.classList.add('wide');
  if (!dlg.open) {
    dlg.showModal();
    dlg.addEventListener('close', () => { ok.hidden = false; dlg.classList.remove('wide'); }, { once: true });
  }
}

$('#dlg-body').addEventListener('change', (ev) => {
  if (/** @type {Element} */ (ev.target).id !== 'ov-only') return;
  S.overviewMissing = /** @type {HTMLInputElement} */ (ev.target).checked;
  showOverview();
});
$('#dlg-body').addEventListener('click', (ev) => {
  const el = /** @type {HTMLElement|null} */ (/** @type {Element} */ (ev.target).closest('[data-ov-place]'));
  if (!el) return;
  ev.preventDefault();
  /** @type {HTMLDialogElement} */ ($('#dlg')).close('cancel');
  const pid = /** @type {string} */ (el.dataset.ovPlace);
  if (el.dataset.ovSpot) startSpot(pid, el.dataset.ovSpot);
  else gotoPlace(pid);
});
$('#btn-overview').addEventListener('click', showOverview);

/** @param {string} title @param {string} html @returns {Promise<boolean>} */
function confirmDialog(title, html) {
  const dlg = /** @type {HTMLDialogElement} */ ($('#dlg'));
  $('#dlg-title').textContent = title;
  $('#dlg-body').innerHTML = html;
  dlg.showModal();
  return new Promise((resolve) => dlg.addEventListener('close', () => resolve(dlg.returnValue === 'ok'), { once: true }));
}

/** 편집 중인 배치는 그대로 두고 place.csv만 다시 읽음. 없어진 id는 지우거나 다른 장소로 바꿈 */
async function reloadPlaces() {
  try {
    const [pl, sp] = await Promise.all([api('/api/places'), api('/api/spots')]);
    S.spotDefs = sp.spots;
    const open = new Set(S.groups.filter((g) => g.open).map((g) => g.title));
    S.places = pl.places;
    S.groups = pl.groups.map((g) => ({ ...g, open: open.has(g.title) }));
    const missing = S.layout.places.map((p) => p.id).filter((id) => !S.places[id]);
    if (!missing.length) {
      renderAll();
      flash(`장소 ${Object.keys(S.places).length}곳 · spot.csv ${S.spotDefs.length}개를 다시 읽음 — 없어진 장소 없음`);
      return;
    }
    const drawn = new Set(S.layout.places.map((p) => p.id));
    const free = Object.values(S.places).filter((p) => !drawn.has(p.id));
    const opts = free.map((p) => `<option value="${p.id}">바꾸기 → ${esc(p.name)} (${p.id})</option>`).join('');
    const rows = missing.map((id) => {
      const doors = S.layout.doors.filter((d) => d.place === id).length;
      const spots = S.layout.spots.filter((s) => s.place === id).length;
      return `<tr><td>${id}<br><small class="muted">문 ${doors} · spot ${spots}</small></td>
        <td><select data-missing="${id}"><option value="">그대로 두기 (빨간 테두리)</option><option value="-">지우기 (문·spot 포함)</option>${opts}</select></td></tr>`;
    }).join('');
    const ok = await confirmDialog(`place.csv에 없는 장소 ${missing.length}곳`,
      `<p>배치에는 있지만 place.csv에서 없어진 id입니다. 각각 어떻게 할지 고르세요.</p><table>${rows}</table>`);
    if (ok) {
      const choice = {};
      document.querySelectorAll('#dlg-body [data-missing]').forEach((el) => {
        const sel = /** @type {HTMLSelectElement} */ (el);
        choice[/** @type {string} */ (sel.dataset.missing)] = sel.value;
      });
      const used = Object.values(choice).filter((v) => v && v !== '-');
      if (new Set(used).size !== used.length) { alert('같은 장소로 두 번 바꿀 수 없습니다'); return; }
      snapshot();
      for (const [id, to] of Object.entries(choice)) {
        if (!to) continue;
        if (to === '-') {
          S.layout.places = S.layout.places.filter((p) => p.id !== id);
          S.layout.doors = S.layout.doors.filter((d) => d.place !== id);
          S.layout.spots = S.layout.spots.filter((s) => s.place !== id);
        } else {
          S.layout.places.forEach((p) => { if (p.id === id) p.id = to; });
          S.layout.doors.forEach((d) => { if (d.place === id) d.place = to; });
          S.layout.spots.forEach((s) => { if (s.place === id) s.place = to; });
        }
        if (S.sel && S.sel.type === 'place' && S.sel.id === id) S.sel = null;
      }
      markDirty();
    }
    renderAll();
  } catch (e) {
    alert(`다시 읽기 실패: ${e.message}`);
  }
}

// ───────────────────────── 시작 ─────────────────────────

async function init() {
  try {
    const [pl, layout, sp] = await Promise.all([api('/api/places'), api('/api/layout'), api('/api/spots')]);
    S.spotDefs = sp.spots;
    S.places = pl.places;
    S.groups = pl.groups.map((g) => ({ ...g, open: false }));
    S.layout = layout;
    for (const k of ['places', 'roads', 'doors', 'spots']) S.layout[k] = S.layout[k] || [];
    // 하위 slot·기본 동작은 spot.csv로 옮김 (SP16) — 배치에는 위치만
    for (const s of S.layout.spots) { delete s.slots; delete s.anim; }
    const bg = S.layout.background;
    if (bg) {
      /** @type {HTMLInputElement} */ ($('#bg-opacity')).value = String(bg.opacity);
      /** @type {HTMLInputElement} */ ($('[data-layer="bg"]')).checked = bg.visible !== false;
      S.layers.bg = bg.visible !== false;
      const img = new Image();
      img.onload = () => { S.bgSize = { w: img.naturalWidth, h: img.naturalHeight }; renderWorld(); };
      img.src = `/${bg.image}`;
    }
    renderAll();
    fitView();
  } catch (e) {
    document.body.innerHTML = `<p style="padding:20px">불러오기 실패: ${esc(e.message)}<br>map/editor/serve.py로 열었는지 확인하세요.</p>`;
  }
}

init();
