// Capture for video 2 — «الدرس مقفل».
// Demo state: capture/reset-demo.sh lesson1-watched  (run it before this script)
//
//   FRAMES=/path/to/frames node capture/v2-locked-lesson.js
const { openRecorder } = require('./lib.js');
const outDir = process.env.FRAMES || require('path').join(__dirname, '..', '.frames');

(async () => {
  // ── Clip 1: locked lesson → lesson 1 → its quiz → result ────────────────
  let r = await openRecorder({ name: 'v2-flow', outDir, startPath: '/courses/1' });
  await r.seconds(0.6);
  await r.drag(180, 600, 150, 14, 'scroll-to-curriculum');
  await r.seconds(1.6);
  r.mark('curriculum');
  await r.seconds(1.0);
  await r.tap(180, 457, 'tap-locked-lesson');
  await r.seconds(3.4);
  r.mark('snackbar-hold-end');
  await r.seconds(2.2); // let the snack bar leave
  r.mark('before-open-lesson');
  await r.seconds(0.5);
  await r.tap(180, 371, 'tap-lesson-1');
  await r.seconds(2.2);
  r.mark('lesson');
  await r.seconds(0.8);
  await r.tap(80, 455, 'tap-to-quiz');
  await r.seconds(1.8);
  r.mark('quiz-page');
  await r.seconds(0.5);
  await r.tap(280, 572, 'tap-start-quiz');
  await r.seconds(1.0);
  await r.tap(93, 437, 'tap-confirm-start');
  await r.seconds(1.8);
  r.mark('question-1');
  await r.seconds(0.4);
  await r.tap(180, 220, 'answer-1');
  await r.seconds(0.9);
  await r.tap(48, 742, 'next-1');
  await r.seconds(0.9);
  r.mark('question-2');
  await r.tap(275, 220, 'answer-2');
  await r.seconds(0.8);
  await r.tap(48, 742, 'next-2');
  await r.seconds(0.9);
  r.mark('question-3');
  await r.tap(180, 250, 'answer-3a');
  await r.seconds(0.35);
  await r.tap(180, 313, 'answer-3b');
  await r.seconds(0.35);
  await r.tap(180, 377, 'answer-3c');
  await r.seconds(0.8);
  await r.tap(48, 742, 'tap-submit');
  await r.seconds(1.0);
  await r.tap(110, 450, 'tap-confirm-submit');
  await r.seconds(3.5);
  r.mark('result');
  await r.seconds(1.5);
  await r.close();

  // ── Clip 2: back on the course — lesson 2 is now open ────────────────────
  r = await openRecorder({ name: 'v2-unlocked', outDir, startPath: '/courses/1' });
  await r.seconds(0.6);
  await r.drag(180, 600, 150, 14, 'scroll-to-curriculum');
  await r.seconds(1.6);
  r.mark('curriculum');
  await r.seconds(2.5);
  await r.drag(180, 560, 380, 40, 'slow-scroll');
  await r.seconds(2.0);
  r.mark('end');
  await r.close();
})().catch((e) => { console.error(e); process.exit(1); });
