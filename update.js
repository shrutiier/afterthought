// Updates: asks GitHub which release is the latest, downloads it, and leaves it ready for the Mac app to swap in on restart.
const fs = require('fs'), path = require('path');
const { promisify } = require('util');
const { pipeline } = require('stream/promises');
const sh = promisify(require('child_process').execFile);

const RELEASES = process.env.AFTERTHOUGHT_RELEASES || 'https://github.com/shrutiier/afterthought/releases';
const APP = process.env.AFTERTHOUGHT_APP || ''; // the .app this server runs inside; empty when run by hand
const DIR = path.join(path.dirname(process.env.AFTERTHOUGHT_DB || __filename), 'update'); // mac/main.swift looks here too
const ID = 'local.afterthought.journal';

const older = (a, b) => { // '1.2.0' before '1.10.0'
  const [x, y] = [a, b].map((v) => v.split('.').map(Number));
  for (let i = 0; i < 3; i++) if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) < (y[i] || 0);
  return false;
};
const parse = (text) => text.split(/^## /m).slice(1).map((s) => {
  const [head, ...lines] = s.split('\n');
  return { version: head.split(' ')[0], date: (/\d{4}-\d\d-\d\d/.exec(head) || [''])[0], notes: lines.filter((l) => l.startsWith('- ')).map((l) => l.slice(2).trim()) };
});
const mine = parse(fs.readFileSync(path.join(__dirname, 'CHANGELOG.md'), 'utf8'));
const version = mine[0].version;

const state = { version, latest: '', newer: false, releases: mine, stage: 'idle', part: 0, error: '', page: `${RELEASES}/latest`, canInstall: false };
// Can't replace itself when opened from the disk image or a quarantined download, or in a folder this user can't change
const canInstall = () => { if (!APP || APP.includes('/AppTranslocation/')) return false; try { fs.accessSync(path.dirname(APP), fs.constants.W_OK); return true; } catch { return false; } };

async function check() {
  if (state.stage !== 'idle') return state;
  try {
    // /releases/latest redirects to the newest release's tag; nothing about the user is sent
    const r = await fetch(`${RELEASES}/latest`, { method: 'HEAD', redirect: 'manual', signal: AbortSignal.timeout(15000) });
    if (r.status >= 500) throw new Error(`GitHub answered ${r.status}`);
    const latest = (/\/tag\/v(\d+\.\d+\.\d+)$/.exec(r.headers.get('location') || '') || [])[1] || '';
    const newer = !!latest && older(version, latest);
    let releases = mine;
    if (newer) {
      const c = await fetch(`${RELEASES}/download/v${latest}/CHANGELOG.md`, { signal: AbortSignal.timeout(15000) }).catch(() => null);
      if (c?.ok) releases = parse(await c.text());
    }
    Object.assign(state, { latest, newer, releases, error: '', canInstall: canInstall() });
  } catch { state.error = "Couldn't check for updates. Try again when you're online."; }
  return state;
}

async function install() {
  if (!state.newer || state.stage !== 'idle' || !canInstall()) return state;
  Object.assign(state, { stage: 'downloading', part: 0, error: '' });
  const zip = path.join(DIR, 'afterthought.zip'), app = path.join(DIR, 'afterthought.app');
  try {
    fs.rmSync(DIR, { recursive: true, force: true }); fs.mkdirSync(DIR, { recursive: true });
    const r = await fetch(`${RELEASES}/download/v${state.latest}/afterthought.zip`);
    if (!r.ok) throw new Error(`download answered ${r.status}`);
    const size = +r.headers.get('content-length'); let got = 0;
    await pipeline(r.body, async function* (src) { for await (const d of src) { got += d.length; if (size) state.part = got / size; yield d; } }, fs.createWriteStream(zip));
    state.stage = 'preparing';
    await sh('ditto', ['-x', '-k', zip, DIR]);
    // whole, really this app, and really the version it says
    await sh('codesign', ['--verify', '--deep', '--strict', app]);
    const info = async (key) => (await sh('plutil', ['-extract', key, 'raw', path.join(app, 'Contents/Info.plist')])).stdout.trim();
    if (await info('CFBundleIdentifier') !== ID || await info('CFBundleShortVersionString') !== state.latest) throw new Error('not the expected app');
    fs.rmSync(zip); state.stage = 'ready';
  } catch (e) {
    console.error('update:', e);
    fs.rmSync(DIR, { recursive: true, force: true });
    Object.assign(state, { stage: 'idle', error: "The update didn't download. Your app hasn't changed." });
  }
  return state;
}
module.exports = { state, check, install, older };
