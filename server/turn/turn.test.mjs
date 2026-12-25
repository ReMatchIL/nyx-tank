// node --test server/turn/
import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { mkdtempSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http2';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { apple, serve } from './turn.mjs';

const key = 'a made-up key for the tests only';
const token = 'ab'.repeat(32), gone = 'cd'.repeat(32);
const example = JSON.parse(readFileSync(new URL('./board.example.json', import.meta.url)));
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const open = (server) => new Promise((r) => server.listen(0, '127.0.0.1', () => r(server.address().port)));

/** Something that answers like Apple. */
async function pretend() {
  const heard = [];
  const server = createServer((ask, reply) => {
    let body = '';
    ask.on('data', (d) => { body += d; });
    ask.on('end', () => {
      heard.push({ path: ask.url, headers: ask.headers, body: JSON.parse(body) });
      const lost = ask.url.endsWith(gone);
      reply.writeHead(lost ? 410 : 200); reply.end(lost ? '{"reason":"Unregistered"}' : '');
    });
  });
  return { heard, server, host: `http://127.0.0.1:${await open(server)}` };
}

async function whole(t, gap) {
  const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  const phone = await pretend(), folder = mkdtempSync(join(tmpdir(), 'turn-'));
  const poke = apple({ host: phone.host, key: privateKey.export({ type: 'pkcs8', format: 'pem' }), keyId: 'KEY', team: 'TEAM', topic: 'com.example.app' });
  const server = serve({ key, folder, poke, gap }), port = await open(server);
  t.after(() => { server.close(); phone.server.close(); });
  const ask = (method, path, body, auth = `Bearer ${key}`) => fetch(`http://127.0.0.1:${port}${path}`, { method, headers: { authorization: auth }, body: body && JSON.stringify(body) });
  return { ask, heard: phone.heard, folder, publicKey };
}

test('nobody gets in without the key', async (t) => {
  const { ask } = await whole(t);
  for (const [m, p, b] of [['GET', '/turn.json'], ['PUT', '/board', example], ['POST', '/phone', { token }]]) assert.equal((await ask(m, p, b, 'Bearer nope')).status, 401);
  assert.equal((await ask('GET', '/data/phones.json')).status, 404);
});

test('keeps the board and refuses nonsense', async (t) => {
  const { ask, folder } = await whole(t);
  assert.equal((await ask('PUT', '/board', example)).status, 204);
  assert.deepEqual((await (await ask('GET', '/turn.json')).json()).projects[0], example.projects[0]);
  assert.equal((await ask('PUT', '/board', { projects: [{ id: 'x', name: 'X', turn: { side: 'cat', what: 'meow', since: 1 } }] })).status, 400);
  assert.equal((await ask('POST', '/phone', { token: '../../x' })).status, 400);
  assert.equal(JSON.parse(readFileSync(join(folder, 'board.json'))).projects.length, 2);
});

test('pokes the phone the way Apple wants it, once for many changes, and not when nothing changed', async (t) => {
  const { ask, heard, publicKey, folder } = await whole(t, 0);
  await ask('POST', '/phone', { token }); await ask('POST', '/phone', { token: gone });
  await ask('PUT', '/board', example);
  const next = structuredClone(example); next.projects[0].turn.side = 'claude';
  await ask('PUT', '/board', next);
  await wait(1500);
  assert.deepEqual(heard.map((h) => h.path), [`/3/device/${token}`, `/3/device/${gone}`]);
  const { headers, body } = heard[0];
  assert.equal(headers['apns-push-type'], 'widgets');
  assert.equal(headers['apns-topic'], 'com.example.app.push-type.widgets');
  assert.deepEqual(body, { aps: { 'content-changed': true } });
  const [head, claims, signature] = headers.authorization.replace('bearer ', '').split('.');
  assert.deepEqual(JSON.parse(Buffer.from(head, 'base64url')), { alg: 'ES256', kid: 'KEY' });
  assert.equal(JSON.parse(Buffer.from(claims, 'base64url')).iss, 'TEAM');
  assert.ok(verify('sha256', Buffer.from(`${head}.${claims}`), { key: publicKey, dsaEncoding: 'ieee-p1363' }, Buffer.from(signature, 'base64url')));
  assert.deepEqual(JSON.parse(readFileSync(join(folder, 'phones.json'))), [token]);
  await ask('PUT', '/board', next); await wait(1200);
  assert.equal(heard.length, 2);
});
