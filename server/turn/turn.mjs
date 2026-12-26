// Tells Whose Turn how the projects stand, and pokes the phone when a turn changes. Needs no packages.
//
//   GET  /turn.json   what the widget shows
//   PUT  /board       the newest state, from whoever knows it (see board.example.json). Not with TOWER, see below
//   POST /phone       a phone that wants to be poked: { "token": "…" }
//
// TOWER = a folder where browsers leave what they see, one <12 hex>.json each (C-Tower does). Then the board comes from there.
//
// Everything asks for "Authorization: Bearer <TURN_KEY>". Without the APNS_ settings it works too, just without poking.
import { createHash, createPrivateKey, sign, timingSafeEqual } from 'node:crypto';
import { lstatSync, readdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { connect } from 'node:http2';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const HEX = /^[0-9a-f]{32,400}$/;
const say = (...words) => console.log(new Date().toISOString(), ...words);

/** Apple's push service, for widgets. */
export function apple({ host, key, keyId, team, topic }) {
  const secret = createPrivateKey(key);
  let badge = '', made = 0;
  // Apple wants a new one at least every hour, and not more than every 20 minutes.
  const pass = () => {
    const now = Math.floor(Date.now() / 1000);
    if (now - made > 45 * 60) {
      const part = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
      const text = `${part({ alg: 'ES256', kid: keyId })}.${part({ iss: team, iat: now })}`;
      badge = `${text}.${sign('sha256', Buffer.from(text), { key: secret, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`;
      made = now;
    }
    return badge;
  };
  /** Says { status, reason }. Status 0 means that Apple couldn't be reached. */
  return (token) => new Promise((done) => {
    const line = connect(host);
    const end = (answer) => { clearTimeout(late); line.destroy(); done(answer); };
    const late = setTimeout(() => end({ status: 0, reason: 'timeout' }), 15_000);
    line.on('error', (e) => end({ status: 0, reason: e.code ?? e.message }));
    const ask = line.request({
      ':method': 'POST', ':path': `/3/device/${token}`, authorization: `bearer ${pass()}`,
      'apns-push-type': 'widgets', 'apns-topic': `${topic}.push-type.widgets`,
      // A phone without a connection still hears of it within the hour.
      'apns-expiration': String(Math.floor(Date.now() / 1000) + 3600),
    });
    let status = 0, body = '';
    ask.setEncoding('utf8');
    ask.on('response', (h) => { status = h[':status']; });
    ask.on('data', (d) => { body += d; });
    ask.on('error', (e) => end({ status: 0, reason: e.code ?? e.message }));
    ask.on('end', () => {
      let reason = '';
      try { reason = JSON.parse(body).reason ?? ''; } catch { /* an empty answer is a good one */ }
      end({ status, reason });
    });
    ask.end(JSON.stringify({ aps: { 'content-changed': true } }));
  });
}

/** Only what the widget needs, or an error. */
export function tidy(board) {
  if (!Array.isArray(board?.projects) || board.projects.length > 100) throw new TypeError('projects?');
  const text = (s, most) => { if (typeof s !== 'string' || !s) throw new TypeError('text?'); return s.slice(0, most); };
  const item = (w) => {
    if (!['you', 'claude'].includes(w?.side) || !Number.isFinite(w.since)) throw new TypeError('turn?');
    return { side: w.side, what: text(w.what, 300), since: w.since };
  };
  return {
    projects: board.projects.map((p) => ({
      id: text(p.id, 100), name: text(p.name, 80), turn: p.turn ? item(p.turn) : null, others: (p.others ?? []).slice(0, 5).map(item),
    })),
  };
}

// One line of plain text: no control characters, and nothing that turns the rest of a line around.
const plain = (s) => (typeof s === 'string' ? s.replace(/[\u0000-\u001f\u007f\u2028-\u202e\u2066-\u2069]+/g, ' ').trim() : s);

/** The board out of the browsers' files. `at` = when that browser last looked. Null when none of them says anything. */
export function fromTower(folder, now = Date.now()) {
  const found = [];
  let names = [];
  try { names = readdirSync(folder).filter((n) => /^[0-9a-f]{12}\.json$/.test(n)).slice(0, 100); } catch { /* nothing there yet */ }
  for (const name of names) {
    try {
      const file = join(folder, name), about = lstatSync(file);
      if (!about.isFile() || about.size > 64 * 1024 || now - about.mtimeMs > 24 * 3600_000) continue;
      const said = JSON.parse(readFileSync(file, 'utf8'));
      if (said.v === 1 && !said.off && Array.isArray(said.projects)) found.push({ said, at: about.mtimeMs, active: Number(said.active) || 0 });
    } catch { /* half a file or none: the next one replaces it */ }
  }
  // The browser he used last speaks, as long as it still looks. If none does, the newest file.
  const live = found.filter((f) => now - f.at < 15 * 60_000).sort((a, b) => b.active - a.active);
  const best = live[0] ?? found.sort((a, b) => b.at - a.at)[0];
  if (!best) return null;
  const seconds = (w) => w && { side: w.side, what: plain(w.what), since: w.since / 1000 };
  const projects = best.said.projects.slice(0, 100).flatMap((p) => {
    try { return tidy({ projects: [{ id: p.id, name: plain(p.name), turn: seconds(p.turn), others: (p.others ?? []).map(seconds) }] }).projects; } catch { return []; }
  });
  return { at: Math.round(best.at / 1000), projects };
}

/** What has to look different for a poke to be worth it. Apple only lets some of them through. */
const gist = (board) => JSON.stringify(board.projects.map((p) => [p.id, p.turn?.side, p.turn?.what, p.turn?.since]).sort());

export function serve({ key, folder, tower, poke, gap = 60_000 }) {
  if (!key || key.length < 24) throw new Error('TURN_KEY needs at least 24 characters');
  const read = (name, or) => { try { return JSON.parse(readFileSync(join(folder, name), 'utf8')); } catch { return or; } };
  const write = (name, value) => { const at = join(folder, name); writeFileSync(`${at}.new`, JSON.stringify(value), { mode: 0o600 }); renameSync(`${at}.new`, at); };
  let board = read('board.json', { projects: [] }), phones = read('phones.json', []);
  let last = 0, waiting = null;

  const pokeAll = async () => {
    waiting = null; last = Date.now();
    for (const token of phones) {
      const { status, reason } = await poke(token);
      say('poke', token.slice(0, 6), status, reason);
      // The widget is gone, or the app was signed anew. The phone reports its new address by itself.
      if (status === 410 || reason === 'BadDeviceToken') { phones = phones.filter((t) => t !== token); write('phones.json', phones); }
    }
  };
  // Many changes at once become one poke.
  const changed = () => { if (poke && !waiting) waiting = setTimeout(() => pokeAll().catch((e) => say('poke failed:', e.message)), Math.max(1000, last + gap - Date.now())); };

  const look = () => {
    const seen = fromTower(tower);
    if (!seen) return;
    const other = gist(seen) !== gist(board);
    board = seen;
    if (other) { write('board.json', board); changed(); }
  };
  const looking = tower && setInterval(look, 5000);
  if (tower) look();

  const digest = (s) => createHash('sha256').update(s).digest();
  const wanted = digest(`Bearer ${key}`);
  const server = createServer((ask, reply) => {
    const answer = (status, body = '') => {
      reply.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      reply.end(body && JSON.stringify(body));
    };
    if (!timingSafeEqual(digest(ask.headers.authorization ?? ''), wanted)) return answer(401);
    const what = `${ask.method} ${ask.url}`;
    if (what === 'GET /turn.json') { if (tower) look(); return answer(200, board); }
    if ((what !== 'PUT /board' || tower) && what !== 'POST /phone') return answer(404);
    let body = '';
    ask.setEncoding('utf8');
    ask.on('data', (d) => { body += d; if (body.length > 200_000) ask.destroy(); });
    ask.on('end', () => {
      let given;
      try {
        given = JSON.parse(body);
        if (what === 'PUT /board') given = tidy(given);
        else if (!HEX.test(given.token)) throw new TypeError('token?');
      } catch (e) { return answer(400, { error: e instanceof TypeError ? e.message : 'json?' }); }
      if (what === 'PUT /board') {
        const other = gist(given) !== gist(board);
        board = given; write('board.json', board);
        if (other) changed();
      } else if (!phones.includes(given.token)) {
        phones = [...phones, given.token].slice(-5); write('phones.json', phones);
        say('new phone', given.token.slice(0, 6));
      }
      answer(204);
    });
  });
  server.on('close', () => { clearTimeout(waiting); clearInterval(looking); });
  return server;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { TURN_KEY, PORT = '4748', FOLDER = '/data', TOWER, APNS_KEY_FILE, APNS_KEY_ID, APNS_TEAM, APNS_TOPIC, APNS_HOST = 'https://api.sandbox.push.apple.com' } = process.env;
  const can = APNS_KEY_FILE && APNS_KEY_ID && APNS_TEAM && APNS_TOPIC;
  const poke = can ? apple({ host: APNS_HOST, key: readFileSync(APNS_KEY_FILE), keyId: APNS_KEY_ID, team: APNS_TEAM, topic: APNS_TOPIC }) : null;
  serve({ key: TURN_KEY, folder: FOLDER, tower: TOWER, poke }).listen(Number(PORT), () => say(`listening on ${PORT}, ${TOWER ? 'reading C-Tower, ' : ''}${can ? 'with' : 'without'} push`));
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => process.exit(0));
}
