// Plays the exported game in a private, muted, headless browser and reports what happened. Needs Node 22 or newer.
//
//   python -m http.server 8060 --directory build/web
//   node tools/build/web_drive.mjs "do=ready;tap Enter;wait 1;tap Enter;wait 1;ready;down KeyW;fps 5;up KeyW;shot ride"
//
// options   url=http://localhost:8060/?perf  browser=chrome|edge|<path>  size=1280x720  dpr=1  mobile=1 (touch screen)  out=build/test  limit=60 (seconds)
// commands  ready (until the game has loaded) | wait <s> | tap|down|up <KeyCode> | click <x> <y> | finger <x> <y> (a tap)
//           pad plug|unplug | pad tap <button> | pad set <button> <0..1> | pad axis <axis> <-1..1>        (standard gamepad numbering)
//           size <w> <h> [dpr] | fps <s> [label] | js <expression> | shot [name]
// Errors on the page are listed at the end; the exit code is 1 if there were any.
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';

const o = { url: 'http://localhost:8060/?perf', browser: 'chrome', size: '1280x720', dpr: '1', mobile: '0', out: 'build/test', limit: '60', do: 'ready;fps 4;shot' };
for (const a of process.argv.slice(2)) o[a.slice(0, a.indexOf('='))] = a.slice(a.indexOf('=') + 1);
const PLACES = {
  chrome: ['C:/Program Files/Google/Chrome/Application/chrome.exe', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium'],
  edge: ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge', '/usr/bin/microsoft-edge'],
};
const exe = (PLACES[o.browser] || [o.browser]).find(existsSync);
if (!exe) { console.log('no such browser here:', o.browser); process.exit(1); }
const sleep = s => new Promise(r => setTimeout(r, s * 1000));

// --- start the browser with its own throw-away profile and connect to it
const [W, H] = o.size.split('x').map(Number);
const profile = mkdtempSync(path.join(tmpdir(), 'followcam-'));
const browser = spawn(exe, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, `--window-size=${W},${H}`, '--mute-audio', '--no-first-run', '--no-default-browser-check',
  '--ignore-gpu-blocklist', '--disable-extensions', '--disable-sync', '--disable-background-networking', '--disable-component-update', '--disable-renderer-backgrounding', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const problems = [];
const finish = async why => {
  if (why) problems.push(why);
  browser.kill();
  await sleep(0.8);
  try { rmSync(profile, { recursive: true, force: true, maxRetries: 8, retryDelay: 400 }); } catch { console.log('could not remove', profile); }
  console.log(problems.length ? 'PROBLEMS\n  ' + problems.slice(0, 20).join('\n  ') : 'NO PROBLEMS');
  process.exit(problems.length ? 1 : 0);
};
setTimeout(() => finish('stopped after ' + o.limit + ' s'), o.limit * 1000);
const address = await new Promise(done => { let text = ''; browser.stderr.on('data', d => { text += d; const m = text.match(/ws:\/\/\S+/); if (m) done(m[0]); }); });
const pages = await (await fetch(address.replace('ws:', 'http:').replace(/\/devtools.*/, '/json'))).json();
const socket = new WebSocket(pages.find(p => p.type === 'page').webSocketDebuggerUrl);
await new Promise(r => socket.addEventListener('open', r));
const waiting = new Map();
let count = 0;
socket.addEventListener('message', e => {
  const { id, result, error, method, params: p } = JSON.parse(e.data);
  if (id) { const [yes, no] = waiting.get(id); waiting.delete(id); error ? no(new Error(error.message)) : yes(result); }
  else if (method === 'Runtime.exceptionThrown') problems.push(p.exceptionDetails.exception?.description || p.exceptionDetails.text);
  else if (method === 'Runtime.consoleAPICalled' && p.type === 'error') problems.push(p.args.map(a => a.value ?? a.description).join(' '));
  else if (method === 'Network.loadingFailed' && !p.canceled) problems.push('loading failed: ' + p.errorText);
  else if (method === 'Network.responseReceived' && p.response.status >= 400) problems.push(p.response.status + ' ' + p.response.url);
});
const cdp = (method, params = {}) => new Promise((yes, no) => { waiting.set(++count, [yes, no]); socket.send(JSON.stringify({ id: count, method, params })); });
const js = async expression => {
  const r = await cdp('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true, userGesture: true });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result.value;
};
const screen = (w, h, dpr) => cdp('Emulation.setDeviceMetricsOverride', { width: +w, height: +h, deviceScaleFactor: +dpr, mobile: o.mobile === '1' });

// --- things that run inside the page
const GAMEPAD = `(() => {
  const pad = { id: 'Test pad (STANDARD GAMEPAD)', index: 0, connected: true, mapping: 'standard', timestamp: 1, axes: [0, 0, 0, 0], buttons: Array.from({ length: 17 }, () => ({ pressed: false, touched: false, value: 0 })) };
  let on = false;
  const tell = type => { const e = new Event(type); e.gamepad = pad; window.dispatchEvent(e); };
  Object.defineProperty(navigator, 'getGamepads', { value: () => [on ? pad : null, null, null, null] });
  window.testPad = { plug() { on = true; tell('gamepadconnected'); }, unplug() { on = false; tell('gamepaddisconnected'); }, axis(i, v) { pad.axes[i] = v; }, set(i, v) { pad.buttons[i] = { pressed: v > 0.5, touched: v > 0, value: v }; } };
})()`;
const FPS = seconds => `new Promise(done => { const gaps = []; let last = performance.now(); const end = last + ${seconds * 1000}; const f = () => { const t = performance.now(); gaps.push(t - last); last = t;
  if (t < end) return requestAnimationFrame(f); gaps.shift(); gaps.sort((a, b) => a - b); const at = q => gaps[Math.floor((gaps.length - 1) * q)].toFixed(1);
  done((gaps.length / gaps.reduce((a, b) => a + b, 0) * 1000).toFixed(1) + ' fps, median ' + at(0.5) + ' ms, 99% ' + at(0.99) + ' ms, worst ' + at(1) + ' ms'); }; requestAnimationFrame(f); })`;

const KEYS = { Space: [' ', 32], Enter: ['Enter', 13], Escape: ['Escape', 27], ShiftLeft: ['Shift', 16], Tab: ['Tab', 9], ArrowLeft: ['ArrowLeft', 37], ArrowUp: ['ArrowUp', 38], ArrowRight: ['ArrowRight', 39], ArrowDown: ['ArrowDown', 40] };
const key = (code, down) => { const [name, number] = KEYS[code] || [code.slice(-1).toLowerCase(), code.charCodeAt(3)]; return cdp('Input.dispatchKeyEvent', { type: down ? 'keyDown' : 'keyUp', code, key: name, windowsVirtualKeyCode: number }); };
const mouse = (type, x, y) => cdp('Input.dispatchMouseEvent', { type, x: +x, y: +y, button: 'left', clickCount: 1 });
const COMMANDS = {
  wait: s => sleep(+s),
  ready: async () => { while (!(await js('!!window.followCamState && window.followCamState !== "loading"').catch(() => false))) await sleep(0.1); console.log('ready:', await js('window.followCamState')); },
  tap: async code => { await key(code, true); await sleep(0.07); await key(code, false); await sleep(0.15); },
  down: code => key(code, true),
  up: code => key(code, false),
  click: async (x, y) => { for (const t of ['mouseMoved', 'mousePressed', 'mouseReleased']) await mouse(t, x, y); },
  finger: async (x, y) => { await cdp('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: +x, y: +y }] }); await sleep(0.09); await cdp('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }); await sleep(0.15); },
  pad: async (what, i, v) => { if (what !== 'tap') return js(`testPad.${what}(${[i, v].filter(q => q !== undefined).join()})`); await js(`testPad.set(${i}, 1)`); await sleep(0.09); await js(`testPad.set(${i}, 0)`); await sleep(0.2); },
  size: (w, h, dpr) => screen(w, h, dpr || o.dpr),
  fps: async (s, label) => console.log(((label || 'speed') + ':').padEnd(10), await js(FPS(+s))),
  js: async (...text) => console.log(JSON.stringify(await js(text.join(' ')))),
  shot: async name => { mkdirSync(o.out, { recursive: true }); const f = path.join(o.out, (name || 'shot') + '.png'); writeFileSync(f, Buffer.from((await cdp('Page.captureScreenshot', { format: 'png' })).data, 'base64')); console.log('picture:', f); },
};

try {
  for (const part of ['Runtime', 'Network', 'Page']) await cdp(part + '.enable');
  await screen(W, H, o.dpr);
  if (o.mobile === '1') await cdp('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  await cdp('Page.addScriptToEvaluateOnNewDocument', { source: GAMEPAD });
  await cdp('Page.navigate', { url: o.url });
  for (const line of o.do.split(';')) {
    const [name, ...args] = line.trim().split(/\s+/);
    if (!COMMANDS[name]) throw new Error('unknown command: ' + name);
    await COMMANDS[name](...args);
  }
} catch (e) { problems.push(e.message); }
await finish();
