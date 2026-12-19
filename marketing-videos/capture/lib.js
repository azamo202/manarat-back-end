// Frame-accurate capture of the real app (the Flutter web build of app/, served
// by a scratch copy of backend/) at phone size.
//
// The page clock is paused and advanced exactly one video frame at a time, and
// a screenshot is taken after every step. The app therefore animates exactly as
// it does for a user (ripples, page transitions, scroll physics, snack bars),
// but the recording never drops a frame, however slow the machine is.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const BASE = process.env.APP_URL || 'http://127.0.0.1:8000';
const FPS = 30;
const VIEW = { width: 360, height: 780 }; // logical phone size → 1080×2340 px
const SCALE = 3;

async function signIn(browser, email, password) {
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'ar' });
  const page = await ctx.newPage();
  await page.goto(BASE + '/login');
  await page.waitForTimeout(3500);
  await page.mouse.click(195, 445);
  await page.keyboard.type(email, { delay: 15 });
  await page.mouse.click(230, 543);
  await page.keyboard.type(password, { delay: 15 });
  await page.mouse.click(195, 620);
  await page.waitForTimeout(3000);
  if (!page.url().includes('/learning')) throw new Error('sign-in failed: ' + page.url());
  const state = await ctx.storageState();
  await ctx.close();
  return state;
}

/** Calls the app's own API as the demo student (used only to set up a demo state). */
async function api(pathname, body) {
  const headers = { Accept: 'application/json', 'Content-Type': 'application/json' };
  const login = await (await fetch(BASE + '/api/login', { method: 'POST', headers, body: JSON.stringify({ email: 'student@manarat.test', password: 'password' }) })).json();
  const token = login.token || login.access_token || login.data.token;
  const reply = await fetch(BASE + '/api' + pathname, { method: 'POST', headers: { ...headers, Authorization: 'Bearer ' + token }, body: JSON.stringify(body) });
  if (!reply.ok) throw new Error(pathname + ' → ' + reply.status);
  return reply.json();
}

/** `guest: true` records the app signed out; otherwise the demo student is signed in. */
async function openRecorder({ name, outDir, storageState, startPath, guest = false }) {
  const browser = await chromium.launch();
  const state = guest ? undefined : storageState || (await signIn(browser, 'student@manarat.test', 'password'));
  const ctx = await browser.newContext({
    viewport: VIEW, deviceScaleFactor: SCALE, locale: 'ar', isMobile: true, hasTouch: true, storageState: state,
  });
  const page = await ctx.newPage();
  const cdp = await ctx.newCDPSession(page);
  await page.clock.install();
  await page.goto(BASE + startPath);
  await page.waitForTimeout(3500); // real time: let the app boot and load its data
  await page.clock.pauseAt(new Date(Date.now() + 1000));

  const dir = path.join(outDir, name);
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  let frame = 0;
  let recording = true;
  const events = [];

  const rec = {
    page, browser, events,
    get frame() { return frame; },
    setRecording(on) { recording = on; },
    mark(label, extra = {}) { events.push({ frame, label, ...extra }); },
    /** Advance the app by n video frames, saving each one. */
    async step(n = 1) {
      for (let i = 0; i < n; i++) {
        await page.clock.runFor(1000 / FPS);
        await page.waitForTimeout(25); // real time for network replies and painting
        if (recording) {
          await page.screenshot({ path: path.join(dir, String(frame).padStart(5, '0') + '.png') });
          frame++;
        }
      }
    },
    async seconds(s) { await rec.step(Math.round(s * FPS)); },
    /** A finger tap; the frames around it are recorded so the ripple shows. */
    async tap(x, y, label = 'tap') {
      events.push({ frame, label, type: 'tap', x, y });
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
      await rec.step(3);
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      await rec.step(1);
    },
    /** A finger drag from (x, y1) to (x, y2) over `frames`, then release (fling). */
    async drag(x, y1, y2, frames = 12, label = 'drag') {
      events.push({ frame, label, type: 'drag', x, y1, y2, frames });
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y: y1 }] });
      await rec.step(1);
      for (let i = 1; i <= frames; i++) {
        const t = i / frames;
        const e = t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
        await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: y1 + (y2 - y1) * e }] });
        await rec.step(1);
      }
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    },
    /** Types into the focused field, one character every `frames` video frames. */
    async type(text, frames = 3, label = 'type') {
      events.push({ frame, label, type: 'type', text });
      for (const ch of text) {
        await page.keyboard.insertText(ch);
        await rec.step(frames);
      }
      events.push({ frame, label: label + '-end' });
    },
    async close() {
      fs.writeFileSync(path.join(outDir, name + '.json'), JSON.stringify({ fps: FPS, frames: frame, view: VIEW, scale: SCALE, events }, null, 2));
      await browser.close();
    },
  };
  return rec;
}

module.exports = { openRecorder, signIn, api, FPS, VIEW, SCALE, BASE };
