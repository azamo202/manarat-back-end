// Capture for video 3 — «أين ذهبت فوائد الدرس؟» (the per-lesson notebook).
// Demo state: capture/reset-demo.sh lesson1-watched  (run it before this script)
//
//   FRAMES=/path/to/frames node capture/v3-notes.js
const { openRecorder } = require('./lib.js');
const outDir = process.env.FRAMES || require('path').join(__dirname, '..', '.frames');

// The sentence typed into the notebook comes from the app's own demo content.
const NOTE = 'التوحيد هو إفراد الله تعالى بالعبادة.';

(async () => {
  // ── Clip 1: the lesson page → «ملاحظاتي» → typing → «تم الحفظ» ────────────
  let r = await openRecorder({ name: 'v3-notes', outDir, startPath: '/courses/1/lessons/1' });
  await r.seconds(0.8);
  await r.drag(180, 620, 300, 18, 'scroll-to-notes');
  await r.seconds(1.6);
  r.mark('notes');
  await r.seconds(1.2);
  await r.tap(180, 600, 'tap-notes');
  await r.seconds(0.7);
  await r.type(NOTE, 3, 'typing');
  await r.seconds(3.5); // «جارٍ الحفظ…» → «تم الحفظ»
  r.mark('saved');
  await r.seconds(2.0);
  await r.close();

  // ── Clip 2: later — course → the same lesson → the note is where it was ──
  r = await openRecorder({ name: 'v3-return', outDir, startPath: '/courses/1' });
  await r.seconds(0.6);
  await r.drag(180, 600, 150, 14, 'scroll-to-curriculum');
  await r.seconds(2.2);
  r.mark('curriculum');
  await r.seconds(0.6);
  await r.tap(180, 371, 'tap-lesson-1');
  await r.seconds(2.4);
  r.mark('lesson');
  await r.seconds(0.4);
  await r.drag(180, 620, 300, 18, 'scroll-to-notes');
  await r.seconds(1.6);
  r.mark('notes');
  await r.seconds(3.0);
  await r.close();
})().catch((e) => { console.error(e); process.exit(1); });
