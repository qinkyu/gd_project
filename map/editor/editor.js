// 배치 편집기 — 마을 레이아웃(임시)용. 빌드 없이 바로 실행되는 순수 JavaScript.
// 좌표 단위는 m. 데이터 = map/layout.json (places · roads · doors · spots)
'use strict';

/**
 * @typedef {{x:number, y:number, w:number, h:number}} Rect
 * @typedef {Rect & {id:string}} PlaceRect           장소 사각형 (id = place.csv id)
 * @typedef {Rect & {id:string}} Road                길 사각형 (id = road_n)
 * @typedef {{id:string, place:string, side:'N'|'E'|'S'|'W', offset:number, width:number, opening?:boolean}} Door
 * @typedef {{id:string, place:string, name:string, x:number, y:number, slots?:number, anim?:string}} Spot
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
  view: { scale: 8, ox: 40, oy: 40 },                // 화면 px = 세계 m × scale + o
  layers: { bg: true, roads: true, places: true, doors: true, spots: true, links: true },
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
      const missing = S.places[p.id] ? '' : ' stroke="#e5645a"';
      out.push(`<rect x="${p.x}" y="${p.y}" width="${p.w}" height="${p.h}" fill="${COLORS[k]}" fill-opacity="${k === 'outdoor' || k === 'front' ? 0.85 : 0.95}" stroke="#151515" stroke-width="${px}"${dash}${missing} data-type="place" data-id="${p.id}"/>`);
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
  if (L.links && S.result) {
    for (const l of S.result.result.links) {
      if (l.parent) continue;
      const a = rectOf(l.from);
      const b = rectOf(l.to);
      if (!a || !b) continue;
      const ax = a.x + a.w / 2, ay = a.y + a.h / 2, bx = b.x + b.w / 2, by = b.y + b.h / 2;
      out.push(`<line x1="${ax}" y1="${ay}" x2="${bx}" y2="${by}" stroke="${COLORS.link}" stroke-width="${1.5 * px}" stroke-dasharray="${5 * px} ${4 * px}" style="pointer-events:none"/>`);
      const mx = (ax + bx) / 2, my = (ay + by) / 2;
      out.push(`<circle cx="${mx}" cy="${my}" r="${8 * px}" fill="#1f3f55" stroke="${COLORS.link}" stroke-width="${px}" style="pointer-events:none"/>`);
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
      out.push(`<circle cx="${s.x}" cy="${s.y}" r="${5 * px}" fill="${c}" stroke="#111" stroke-width="${px}" data-type="spot" data-id="${s.id}"/>`);
      if (scale >= 6) out.push(`<text class="spot-lbl" x="${s.x + 7 * px}" y="${s.y + 4 * px}" font-size="${10 * px}">${esc(s.name)}</text>`);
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
    out.push(`<rect class="handle" x="${s[0] - hs / 2}" y="${s[1] - hs / 2}" width="${hs}" height="${hs}" data-handle="d0"/>`);
    out.push(`<rect class="handle" x="${s[2] - hs / 2}" y="${s[3] - hs / 2}" width="${hs}" height="${hs}" data-handle="d1"/>`);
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
    const ids = g.ids.filter((id) => !filter || id.includes(filter) || (S.places[id]?.name || '').toLowerCase().includes(filter));
    if (!ids.length) continue;
    const n = ids.filter((id) => drawn.has(id)).length;
    total += ids.length;
    done += n;
    const open = filter || ids.some((id) => S.sel?.id === id || S.pending === id) || g.open ? ' open' : '';
    html.push(`<details class="group" data-group="${esc(g.title)}"${open}><summary>${esc(g.title)} <small>${n}/${ids.length}</small></summary>`);
    for (const id of ids) {
      const p = S.places[id];
      const cls = ['prow', drawn.has(id) ? 'drawn' : '', p.kind === 'room' || p.kind === 'vehicle' ? 'room' : '',
        S.sel?.type === 'place' && S.sel.id === id ? 'sel' : '', S.pending === id ? 'pending' : ''].join(' ');
      html.push(`<div class="${cls}" data-pid="${id}"><span class="dot"></span>${esc(p.name)}<span class="pid">${id}</span></div>`);
    }
    html.push('</details>');
  }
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
    const spots = S.layout.spots.filter((s) => s.place === o.id).map((s) => s.name);
    html = `<p><b>${esc(p?.name || o.id)}</b> <span class="kv">${o.id}</span></p>
      <p class="kv">종류 ${p?.kind || '?'} · parent ${p?.parent || '-'} · 문 ${doors} · spot ${spots.length ? esc(spots.join(', ')) : '없음'}</p>
      ${rectFields(o)}`;
    if (!p) html += '<p class="msg">place.csv에 없는 장소</p>';
    if (p && p.kind !== 'outdoor' && !doors) html += '<p class="msg">문이 없음 (W4)</p>';
  } else if (S.sel.type === 'road') {
    html = `<p><b>길</b> <span class="kv">${o.id}</span></p>${rectFields(o)}`;
  } else if (S.sel.type === 'door') {
    const d = /** @type {Door} */ (o);
    const side = { N: '위', E: '오른쪽', S: '아래', W: '왼쪽' }[d.side];
    html = `<p><b>문</b> <span class="kv">${d.id} · ${esc(S.places[d.place]?.name || d.place)} · ${side} 면</span></p>
      <div class="row4">${num('offset', d.offset, DOOR_SNAP)}${num('width', d.width, DOOR_SNAP)}</div>
      <label><span>문짝 없음</span><input type="checkbox" data-f="opening" ${d.opening ? 'checked' : ''}></label>`;
  } else {
    const s = /** @type {Spot} */ (o);
    const kind = s.name.startsWith('i_') ? '아이템 spot (ItemSpots)' : '캐릭터 spot (Spots)';
    const err = spotProblems(s);
    html = `<p><b>spot</b> <span class="kv">${s.id} · ${esc(S.places[s.place]?.name || s.place)} · ${kind}</span></p>
      <label><span>이름</span><input type="text" data-f="name" value="${esc(s.name)}"></label>
      <label><span>하위 slot</span><input type="number" min="0" step="1" data-f="slots" value="${s.slots || 0}"></label>
      <label><span>기본 동작</span><input type="text" data-f="anim" value="${esc(s.anim || '')}" placeholder="(선택) 예: wipe, sit"></label>
      <div class="row4">${num('x', s.x)}${num('y', s.y)}</div>
      ${err.map((e) => `<p class="msg">${esc(e)}</p>`).join('')}
      <p class="kv">예약: entry · i_entry · i_… (아이템) · bed_… (침대) · seat_… (의자)</p>`;
  }
  html += '<div class="buttons"><button id="btn-del">지우기 (Del)</button></div>';
  box.innerHTML = html;
}

/** spot 이름 규칙 (SP10·SP11·SP9) */
function spotProblems(s) {
  const out = [];
  if (!SPOT_NAME.test(s.name)) out.push('이름은 영어 소문자 snake_case (SP10)');
  if (s.name.startsWith(`${s.place}_`)) out.push('장소 이름을 붙이지 않음 (SP10)');
  if (S.layout.spots.some((o) => o !== s && o.place === s.place && o.name === s.name)) out.push('같은 장소에 같은 이름이 있음 (SP11)');
  if (s.name.startsWith('bed_') && s.slots) out.push('침대 spot은 하위 slot 없음 (SP9)');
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
    door: '건물·방·차의 가장자리를 따라 끌기 (클릭 = 1 m 문)',
    spot: '장소 안을 클릭 — 이름은 속성에서 (entry · i_entry 필수)',
  };
  $('#st-tool').textContent = hints[S.tool];
  $('#hint').textContent = S.tool === 'place' && !S.pending ? hints.place : '';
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

/** 문 도구: 점 근처의 장소 가장자리 (건물·방·차만) */
function edgeAt(x, y) {
  const tol = 8 / S.view.scale;
  let best = null;
  for (const p of S.layout.places) {
    if (S.places[p.id]?.kind === 'outdoor') continue;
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
    if (!e) { flash('건물·방·차의 가장자리를 눌러 주세요'); return; }
    S.drag = { mode: 'door', edge: e, t0: snap(e.t, DOOR_SNAP), t1: snap(e.t, DOOR_SNAP) };
    S.drag.doorPreview = previewDoor(S.drag);
    renderWorld();
    return;
  }
  if (S.tool === 'spot') {
    const p = placeAt(w.x, w.y);
    if (!p) { flash('장소 안을 눌러 주세요'); return; }
    snapshot();
    const names = new Set(S.layout.spots.filter((s) => s.place === p.id).map((s) => s.name));
    const name = !names.has('entry') ? 'entry' : !names.has('i_entry') ? 'i_entry' : newSpotName(names);
    const s = { id: newId('spot'), place: p.id, name, x: snap(w.x, 0.25), y: snap(w.y, 0.25), slots: 0, anim: '' };
    S.layout.spots.push(s);
    S.sel = { type: 'spot', id: s.id };
    markDirty();
    renderAll();
    const inp = /** @type {HTMLInputElement|null} */ (document.querySelector('#props [data-f="name"]'));
    if (inp && name.startsWith('spot_')) { inp.focus(); inp.select(); }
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
    const d = { id: newId('door'), place: dr.edge.place, side: dr.edge.side, offset: a, width: b - a, opening: false };
    clampDoor(d);
    S.layout.doors.push(d);
    S.sel = { type: 'door', id: d.id };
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
  const pid = /** @type {string} */ (row.dataset.pid);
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
});
$('#place-list').addEventListener('toggle', (ev) => {
  const d = /** @type {HTMLDetailsElement} */ (ev.target);
  const g = S.groups.find((x) => x.title === d.dataset.group);
  if (g) g.open = d.open;
}, true);
$('#place-filter').addEventListener('input', renderPlaceList);

$('#props').addEventListener('change', (ev) => {
  const inp = /** @type {HTMLInputElement} */ (ev.target);
  const f = inp.dataset.f;
  if (!f || !S.sel) return;
  const o = findSel(S.sel);
  if (!o) return;
  snapshot();
  if (f === 'opening') o.opening = inp.checked;
  else if (f === 'name' || f === 'anim') o[f] = inp.value.trim();
  else if (f === 'slots') o.slots = Math.max(0, Math.round(Number(inp.value) || 0));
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
  if (/** @type {Element} */ (ev.target).id === 'btn-del') deleteSelection();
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
  if (ev.key === 'Escape') { S.pending = null; S.sel = null; setTool('select'); renderAll(); return; }
  const k = ev.key.toLowerCase();
  const map = { v: 'select', p: 'place', r: 'road', d: 'door', s: 'spot' };
  if (map[k]) { setTool(map[k]); renderAll(); }
  if (k === 'f') fitView();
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

async function save() {
  try {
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
    const rows = r.changes.map((c) => `<tr><td>${kind[c.type]}</td><td>${esc(c.from)} ↔ ${esc(c.to)}</td><td>${c.old || '-'} → ${c.new || '-'}${c.fixed ? ` (확정값 ${c.fixed} 함께 삭제)` : ''}</td></tr>`).join('');
    const ok = await confirmDialog('csv_edited/place_link.csv에 쓸까요?',
      `${errs ? `<p class="msg">오류 ${errs}개가 있음 — 길이 안 이어진 연결은 기존 값을 그대로 둠</p>` : ''}
       <p>변경 ${r.changes.length}개 (배치도 함께 저장, 이전 place_link는 map/backup/에)</p>
       <table><tr><th></th><th>연결</th><th>분</th></tr>${rows}</table>`);
    if (!ok) return;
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
    const pl = await api('/api/places');
    const open = new Set(S.groups.filter((g) => g.open).map((g) => g.title));
    S.places = pl.places;
    S.groups = pl.groups.map((g) => ({ ...g, open: open.has(g.title) }));
    const missing = S.layout.places.map((p) => p.id).filter((id) => !S.places[id]);
    if (!missing.length) {
      renderAll();
      flash(`장소 ${Object.keys(S.places).length}곳을 다시 읽음 — 없어진 장소 없음`);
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
    const [pl, layout] = await Promise.all([api('/api/places'), api('/api/layout')]);
    S.places = pl.places;
    S.groups = pl.groups.map((g) => ({ ...g, open: false }));
    S.layout = layout;
    for (const k of ['places', 'roads', 'doors', 'spots']) S.layout[k] = S.layout[k] || [];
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
