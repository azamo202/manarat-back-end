// Capture for video 1 — «تابع من حيث توقفت».
// Demo state: lesson 1 watched and its quiz passed (run capture/v4-quiz.js
// first, on a fresh `reset-demo.sh lesson1-watched`); this script then stops
// lesson 2 part-way through the app's own API.
//
//   FRAMES=/path/to/frames node capture/v1-resume.js
const { openRecorder, api } = require('./lib.js');
const outDir = process.env.FRAMES || require('path').join(__dirname, '..', '.frames');

(async () => {
  await api('/lessons/2/progress', { seconds: 260, completed: false });

  // ── Clip 1: the course — lessons in order, one after another ─────────────
  let r = await openRecorder({ name: 'v1-course', outDir, startPath: '/courses/1' });
  await r.seconds(0.6);
  await r.drag(180, 600, 150, 14, 'scroll-to-curriculum');
  await r.seconds(1.6);
  r.mark('curriculum');
  await r.seconds(3.0);
  await r.drag(180, 560, 380, 44, 'slow-scroll');
  await r.seconds(3.0);
  r.mark('end');
  await r.close();

  // ── Clip 2: home → «تابع من حيث توقفت» → the lesson, where it was left ────
  r = await openRecorder({ name: 'v1-home', outDir, startPath: '/' });
  await r.seconds(3.0);
  r.mark('home');
  await r.seconds(0.5);
  await r.tap(180, 528, 'tap-continue');
  await r.seconds(2.6);
  r.mark('lesson');
  await r.seconds(4.0);
  r.mark('end');
  await r.close();
})().catch((e) => { console.error(e); process.exit(1); });
