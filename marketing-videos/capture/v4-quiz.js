// Capture for video 4 — «اختبر فهمك في ثلاث خطوات».
// Demo state: capture/reset-demo.sh lesson1-watched  (run it before this script)
//
//   FRAMES=/path/to/frames node capture/v4-quiz.js
const { openRecorder } = require('./lib.js');
const outDir = process.env.FRAMES || require('path').join(__dirname, '..', '.frames');

(async () => {
  const r = await openRecorder({ name: 'v4-quiz', outDir, startPath: '/courses/1/lessons/1' });
  await r.seconds(2.5);
  r.mark('lesson');
  await r.seconds(0.5);
  await r.tap(80, 455, 'tap-to-quiz');
  await r.seconds(1.8);
  r.mark('quiz-page');
  await r.seconds(2.0);
  await r.tap(280, 572, 'tap-start-quiz');
  await r.seconds(1.1);
  await r.tap(93, 437, 'tap-confirm-start');
  await r.seconds(1.8);
  r.mark('question-1');
  await r.seconds(0.8);
  await r.tap(180, 220, 'answer-1');
  await r.seconds(1.6);
  await r.tap(48, 742, 'next-1');
  await r.seconds(0.9);
  r.mark('question-2');
  await r.seconds(0.4);
  await r.tap(275, 220, 'answer-2');
  await r.seconds(1.2);
  await r.tap(48, 742, 'next-2');
  await r.seconds(0.9);
  r.mark('question-3');
  await r.seconds(0.4);
  await r.tap(180, 250, 'answer-3a');
  await r.seconds(0.45);
  await r.tap(180, 313, 'answer-3b');
  await r.seconds(0.45);
  await r.tap(180, 377, 'answer-3c');
  await r.seconds(1.6);
  await r.tap(48, 742, 'tap-submit');
  await r.seconds(1.1);
  await r.tap(110, 450, 'tap-confirm-submit');
  await r.seconds(3.2);
  r.mark('result');
  await r.seconds(2.0);
  await r.drag(180, 620, 240, 44, 'scroll-to-review');
  await r.seconds(2.2);
  r.mark('review');
  await r.drag(180, 600, 330, 44, 'scroll-review');
  await r.seconds(2.5);
  r.mark('end');
  await r.close();
})().catch((e) => { console.error(e); process.exit(1); });
