// node test.js — runs the server on a throwaway journal, with a stand-in for the Claude CLI.
const assert = require('assert'), fs = require('fs'), os = require('os'), path = require('path'), { spawn, execFileSync } = require('child_process'), http = require('http');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'afterthought-'));
fs.writeFileSync(path.join(dir, 'claude'), '#!/bin/sh\ncat >/dev/null\nsleep 0.5\nprintf "Calm\\n"\n', { mode: 0o755 });
const PORT = 4390, base = `http://localhost:${PORT}`;
// a stand-in for GitHub's releases, carrying version 99.0.0 of a tiny signed app
const REL = 4391, app = path.join(dir, 'new', 'afterthought.app'), zip = path.join(dir, 'afterthought.zip');
fs.mkdirSync(path.join(app, 'Contents/MacOS'), { recursive: true }); fs.mkdirSync(path.join(dir, 'Apps'));
fs.copyFileSync('/usr/bin/true', path.join(app, 'Contents/MacOS/afterthought'));
fs.writeFileSync(path.join(app, 'Contents/Info.plist'), '<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.afterthought.journal</string><key>CFBundleExecutable</key><string>afterthought</string><key>CFBundleShortVersionString</key><string>99.0.0</string></dict></plist>');
execFileSync('codesign', ['--force', '-s', '-', app], { stdio: 'ignore' });
execFileSync('ditto', ['-c', '-k', '--keepParent', app, zip]);
const rel = http.createServer((q, a) => {
  if (q.url === '/latest') { a.writeHead(302, { location: `http://localhost:${REL}/tag/v99.0.0` }); return a.end(); }
  if (q.url.endsWith('CHANGELOG.md')) return a.end('# x\n\n## 99.0.0 - 2099-01-01\n\n- A new thing.\n\n## 0.0.1 - 2000-01-01\n\n- Old.\n');
  a.end(fs.readFileSync(zip));
}).listen(REL);
const srv = spawn(process.execPath, [path.join(__dirname, 'server.js')], { env: { ...process.env, PORT, AFTERTHOUGHT_RELEASES: `http://localhost:${REL}`, AFTERTHOUGHT_APP: path.join(dir, 'Apps/afterthought.app'), AFTERTHOUGHT_DB: path.join(dir, 'entries.json'), PATH: `${dir}:${process.env.PATH}` } });
const call = async (p, method = 'GET', body, type = 'application/json') => {
  const r = await fetch(`${base}/api${p}`, { method, headers: { 'Content-Type': type }, body: body && type.endsWith('json') ? JSON.stringify(body) : body });
  return { code: r.status, ...(await r.json()) };
};
(async () => {
  await new Promise((r) => srv.stdout.once('data', r));
  const { id } = await call('', 'POST', { body: 'A calm page about work and trains.' });
  // video upload + byte ranges
  const up = await call(`/${id}/images`, 'POST', Buffer.from('0123456789'), 'video/quicktime');
  const name = up.images[0]; assert.match(name, /\.mov$/);
  const range = async (h) => { const r = await fetch(`${base}/img/${name}`, { headers: h ? { Range: h } : {} }); return [r.status, await r.text()]; };
  assert.deepEqual(await range('bytes=2-4'), [206, '234']);
  assert.deepEqual(await range('bytes=-3'), [206, '789']);
  assert.deepEqual(await range('bytes=7-'), [206, '789']);
  assert.deepEqual(await range(), [200, '0123456789']);
  assert.equal((await range('bytes=50-'))[0], 416);
  assert.equal((await call(`/${id}/images`, 'POST', Buffer.from('x'), 'text/html')).code, 415);
  // places are cleaned, and moving a picture does not count as new writing
  const before = (await call('', 'GET'))[0].updated;
  const put = await call(`/${id}`, 'PUT', { body: 'A calm page about work and trains.', places: [{ name, at: 999, side: 'left', w: 500 }, { name: '../x', at: 0, side: 'left', w: 40 }, { name, at: 0, side: 'up', w: 40 }] });
  assert.deepEqual(put.places, [{ name, side: 'left', at: 34, w: 100 }]); assert.equal(put.updated, before);
  // a save made while Sage is reading or replying survives
  const slow = [call(`/${id}/reflect`, 'POST', {}), call(`/${id}/mood`, 'POST', {})];
  await new Promise((r) => setTimeout(r, 150));
  await call(`/${id}`, 'PUT', { body: 'Written while Sage was thinking.' });
  const [reflected, read] = await Promise.all(slow);
  assert.equal(reflected.messages.length, 1); assert.equal(read.mood, 'calm');
  const e = (await call('', 'GET'))[0];
  assert.equal(e.body, 'Written while Sage was thinking.'); assert.equal(e.messages.length, 1); assert.notEqual(e.moodFor, e.updated);
  // a page Claude can't label is still marked read, so it never blocks the others
  fs.writeFileSync(path.join(dir, 'claude'), '#!/bin/sh\ncat >/dev/null\nprintf "none\\n"\n');
  const thin = await call(`/${id}/mood`, 'POST', {});
  assert.deepEqual([thin.code, thin.mood, thin.moodFor], [200, null, e.updated]);
  const says = (text) => fs.writeFileSync(path.join(dir, 'claude'), `#!/bin/sh\ncat >/dev/null\nprintf "${text}"\n`);
  // even a few words get filed; an empty page is never sent
  says('sad'); const { id: short } = await call('', 'POST', { body: 'Rain again' });
  assert.equal((await call(`/${short}/mood`, 'POST', {})).mood, 'sad');
  await call(`/${short}`, 'PUT', { body: '' }); assert.equal((await call(`/${short}/mood`, 'POST', {})).code, 400);
  await call(`/${short}`, 'DELETE');
  // Sage reads a long page to its end
  fs.writeFileSync(path.join(dir, 'claude'), '#!/bin/sh\nif grep -q "THE END"; then echo hopeful; else echo calm; fi\n');
  const { id: long } = await call('', 'POST', { body: 'word '.repeat(6000) + 'THE END' }); assert.equal((await call(`/${long}/mood`, 'POST', {})).mood, 'hopeful');
  await call(`/${long}`, 'DELETE');
  // looking back: only what the pages really say is kept, and it goes when its page does
  { const t = await call('', 'POST', { body: 'We ate mangoes on the steps.' }), u = await call('', 'POST', { body: 'Long week, but the mangoes helped.' });
    const db = path.join(dir, 'entries.json'), all = JSON.parse(fs.readFileSync(db)); all.find((x) => x.id === t.id).created -= 5 * 864e5; fs.writeFileSync(db, JSON.stringify(all));
    assert.deepEqual(await call('/finds'), { code: 200, asked: false });
    assert.equal((await call('/finds', 'POST', { provider: 'off' })).code, 400);
    // newest first, so the old page is last
    const n = all.filter((x) => !x.deleted && x.body.trim()).length;
    fs.writeFileSync(path.join(dir, 'reply'), 'Here: ' + JSON.stringify({ patterns: [{ text: 'Mangoes seem to help.', pages: [1, n] }, { text: 'One page only.', pages: [1, 1, 99] }],
      moments: [{ text: 'Mangoes on the steps.', page: n, quote: 'ate mangoes  on' }, { text: 'Made up.', page: n, quote: 'flew to Paris' }, { text: 'Too new.', page: 1, quote: 'Long week' }] }));
    fs.writeFileSync(path.join(dir, 'claude'), `#!/bin/sh\ncat >/dev/null\ncat ${dir}/reply\n`);
    const f = await call('/finds', 'POST', { provider: 'claude' });
    assert.deepEqual([f.code, f.stale, f.patterns.map((p) => p.text), f.moments.map((m) => m.text)], [200, false, ['Mangoes seem to help.'], ['Mangoes on the steps.']]);
    says('no idea'); assert.equal((await call('/finds', 'POST', {})).code, 502); assert.equal((await call('/finds')).patterns.length, 1);
    await call(`/${t.id}`, 'DELETE'); assert.doesNotMatch(fs.readFileSync(path.join(dir, 'finds.json'), 'utf8'), /angoes/);
    await call(`/${u.id}`, 'DELETE'); }
  { // a page's summary is asked for once, kept, and asked for again only when its words change
    const { id: g } = await call('', 'POST', { body: 'First words.' }), gist = async (o = {}) => { const r = await call(`/${g}/gist`, 'POST', o); return r.gist || r.code; };
    says('You began.'); assert.equal(await gist(), 'You began.');
    says('Something else.'); assert.equal(await gist(), 'You began.');
    await call(`/${g}`, 'PUT', { body: 'Other words.' }); assert.equal(await gist(), 'Something else.');
    await call(`/${g}`, 'PUT', { body: 'New again.' }); says(''); assert.equal(await gist(), 502); assert.equal(await gist({ provider: 'off' }), 400);
    await call(`/${g}`, 'DELETE');
  }
  // Sage off means no AI is run at all; and when on, Claude Code is told to keep no copy
  fs.writeFileSync(path.join(dir, 'claude'), `#!/bin/sh\ncat >/dev/null\ncase "$*" in *--no-session-persistence*) echo yes;; *) echo no;; esac >> ${dir}/ran\necho calm\n`);
  for (const p of [`/${id}/mood`, `/${id}/reflect`]) assert.equal((await call(p, 'POST', { provider: 'off' })).code, 400);
  assert.ok(!fs.existsSync(path.join(dir, 'ran')));
  for (const p of [`/${id}/mood`, `/${id}/reflect`]) await call(p, 'POST', { provider: 'claude' });
  assert.deepEqual(fs.readFileSync(path.join(dir, 'ran'), 'utf8').trim().split('\n'), ['yes', 'yes']);
  // the page loads nothing from outside and isn't allowed to
  const page = await fetch(base); assert.match(page.headers.get('content-security-policy'), /default-src 'self'/);
  assert.doesNotMatch(await page.text(), /(src|href)="https?:|url\(["']?https?:/);
  assert.equal((await fetch(`${base}/fonts/Inter.woff2`)).status, 200); assert.equal((await fetch(`${base}/fonts/..%2Fserver.js`)).status, 404);
  // a feeling you choose beats Sage's
  const patch = (body) => call(`/${id}`, 'PATCH', body);
  assert.equal((await patch({ mood: 'nonsense' })).code, 400);
  says('calm'); await patch({ mood: 'tired' });
  assert.equal((await call(`/${id}/mood`, 'POST', {})).mood, 'tired');
  await patch({ mood: null }); assert.equal((await call(`/${id}/mood`, 'POST', {})).mood, 'calm');
  // a category of your own: named, reused whatever the capitals, and known to Sage while a page uses it
  for (const category of [{ name: ' ', tint: 0 }, { name: 'x'.repeat(25), tint: 0 }, { name: 'Work', tint: 8 }, { name: 5, tint: 1 }]) assert.equal((await patch({ category })).code, 400);
  const mine = await patch({ category: { name: ' Side  project ', tint: 3 } }); assert.deepEqual([mine.mood, mine.tint, mine.moodSet], ['c:Side project', 3, true]);
  const { id: other } = await call('', 'POST', { body: 'Built the shelf.' });
  const again = await call(`/${other}`, 'PATCH', { category: { name: 'side project', tint: 5 } }); assert.deepEqual([again.mood, again.tint], ['c:Side project', 3]);
  await call(`/${other}`, 'PATCH', { mood: null }); says('Side project.'); const filed = await call(`/${other}/mood`, 'POST', {}); assert.deepEqual([filed.mood, filed.tint], ['c:Side project', 3]);
  assert.equal((await patch({ mood: 'tired' })).tint, undefined);
  await call(`/${other}`, 'DELETE');
  // updates: found, noted, downloaded, checked; a broken download is refused and cleaned up
  const { older } = require('./update.js');
  assert.deepEqual([older('1.2.0', '1.10.0'), older('1.1.0', '1.1.0'), older('2.0.0', '1.9.9')], [true, false, false]);
  const found = await call('/update');
  assert.deepEqual([found.latest, found.newer, found.canInstall, found.releases], ['99.0.0', true, true, [{ version: '99.0.0', date: '2099-01-01', notes: ['A new thing.'] }, { version: '0.0.1', date: '2000-01-01', notes: ['Old.'] }]]);
  const fetchUpdate = async () => { let u = await call('/update', 'POST', {}); while (['downloading', 'preparing'].includes(u.stage)) { await new Promise((r) => setTimeout(r, 50)); u = await call('/update?peek'); } return u; };
  const good = fs.readFileSync(zip), fresh = path.join(dir, 'update/afterthought.app');
  fs.appendFileSync(path.join(app, 'Contents/Info.plist'), ' '); execFileSync('ditto', ['-c', '-k', '--keepParent', app, zip]); // changed after signing
  const bad = await fetchUpdate(); assert.deepEqual([bad.stage, !!bad.error, fs.existsSync(fresh)], ['idle', true, false]);
  fs.writeFileSync(zip, good);
  assert.equal((await fetchUpdate()).stage, 'ready'); assert.ok(fs.existsSync(fresh));
  // other websites can't read or change the journal
  assert.equal((await fetch(`${base}/api`, { headers: { Origin: 'https://example.com' } })).status, 403);
  assert.equal((await fetch(`${base}/api`, { headers: { Origin: base } })).status, 200);
  const gone = await call(`/${id}/images?name=${name}`, 'DELETE');
  assert.deepEqual([gone.images, gone.places, fs.readdirSync(path.join(dir, 'images'))], [[], [], []]);
  console.log('ok');
})().catch((e) => { console.error(e); process.exitCode = 1; }).finally(() => { srv.kill(); rel.close(); rel.closeAllConnections(); fs.rmSync(dir, { recursive: true, force: true }); });
