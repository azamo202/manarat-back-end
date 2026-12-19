// Renders a composition to out/<name>.mp4 (H.264 + AAC, 1080×1920, 30 fps),
// or a set of still frames for checking.
//
//   node render.mjs V2LockedLesson                 → out/…mp4
//   node render.mjs V2LockedLesson --stills 0,30,90 [--dir some/folder]
//
// BROWSER can point to a Chrome Headless Shell binary when Remotion is not
// allowed to download its own.
import { bundle } from '@remotion/bundler';
import { renderMedia, renderStill, selectComposition } from '@remotion/renderer';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const [id, ...rest] = process.argv.slice(2);
if (!id) throw new Error('usage: node render.mjs <CompositionId> [--stills a,b,c] [--dir folder] [--out name]');
const arg = (name) => (rest.includes(name) ? rest[rest.indexOf(name) + 1] : undefined);
const browserExecutable = process.env.BROWSER || undefined;
const root = path.dirname(new URL(import.meta.url).pathname);

const serveUrl = await bundle({ entryPoint: path.join(root, 'src/index.ts') });
const composition = await selectComposition({ serveUrl, id, browserExecutable });

if (arg('--stills')) {
  const dir = arg('--dir') || path.join(root, 'out', 'check');
  fs.mkdirSync(dir, { recursive: true });
  for (const frame of arg('--stills').split(',').map(Number)) {
    const output = path.join(dir, `${id}-${String(frame).padStart(4, '0')}.png`);
    await renderStill({ composition, serveUrl, frame, output, browserExecutable });
    console.log(output);
  }
  process.exit(0);
}

const name = arg('--out') || id;
const raw = path.join(root, 'out', `.${name}.video.mp4`);
const final = path.join(root, 'out', `${name}.mp4`);
fs.mkdirSync(path.dirname(final), { recursive: true });

await renderMedia({
  composition,
  serveUrl,
  codec: 'h264',
  crf: 16,
  pixelFormat: 'yuv420p',
  colorSpace: 'bt709',
  outputLocation: raw,
  muted: true,
  browserExecutable,
  onProgress: ({ progress }) => process.stdout.isTTY && process.stdout.write(`\rrendering ${(progress * 100).toFixed(0)}%`),
});
console.log();

// The narration is the only sound. With a voice file the track is levelled to
// −14 LUFS: gentle compression, one fixed gain and a peak limiter (no pumping
// between sentences); the gain is corrected until the measured result is on
// target. Without a voice file the video gets a silent track, so every
// delivery has the same container layout.
const voice = path.join(root, 'voiceover', `${name}.wav`);
const seconds = String(composition.durationInFrames / composition.fps);
let audio = ['-f', 'lavfi', '-t', seconds, '-i', 'anullsrc=channel_layout=stereo:sample_rate=48000'];
if (fs.existsSync(voice)) {
  const chain = (gain) =>
    `highpass=f=70,aresample=48000,aformat=channel_layouts=stereo,acompressor=threshold=-22dB:ratio=2.5:attack=5:release=90,volume=${gain.toFixed(2)}dB,alimiter=limit=0.84:attack=2:release=60:level=false`;
  const loudnessOf = (gain) => {
    const log = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', voice, '-af', `${chain(gain)},ebur128=framelog=quiet`, '-f', 'null', '-'], { encoding: 'utf8' }).stderr;
    return Number(log.match(/I:\s+(-?[\d.]+) LUFS/g).pop().match(/-?[\d.]+/)[0]);
  };
  let gain = 0;
  let loudness = loudnessOf(gain);
  for (let pass = 0; pass < 6 && Math.abs(loudness + 14) > 0.2; pass++) {
    gain += -14 - loudness;
    loudness = loudnessOf(gain);
  }
  audio = ['-i', voice, '-af', `${chain(gain)},apad`, '-t', seconds];
  console.log(`narration: ${gain.toFixed(1)} dB gain → ${loudness} LUFS`);
}
execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', raw, ...audio, '-map', '0:v:0', '-map', '1:a:0', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-ac', '2', '-movflags', '+faststart', final]);
fs.rmSync(raw);
console.log(final, fs.existsSync(voice) ? '(with narration)' : '(no narration file — silent audio track)');
