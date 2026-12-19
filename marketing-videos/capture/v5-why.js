// Capture for video 5 — «من أين تبدأ طلب العلم؟».
// Any signed-in demo state works for the catalogue; the home page is recorded
// signed out, where its heading pill reads «منصة علمية مجانية».
//
//   FRAMES=/path/to/frames node capture/v5-why.js
const { openRecorder } = require('./lib.js');
const outDir = process.env.FRAMES || require('path').join(__dirname, '..', '.frames');

(async () => {
  let r = await openRecorder({ name: 'v5-catalog', outDir, startPath: '/courses' });
  await r.seconds(4.5);
  r.mark('end');
  await r.close();

  r = await openRecorder({ name: 'v5-guest-home', outDir, startPath: '/', guest: true });
  await r.seconds(3.5);
  r.mark('hero');
  await r.drag(180, 640, 250, 50, 'slow-scroll');
  await r.seconds(3.0);
  r.mark('end');
  await r.close();
})().catch((e) => { console.error(e); process.exit(1); });
