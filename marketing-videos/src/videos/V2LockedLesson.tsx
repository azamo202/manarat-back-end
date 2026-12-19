import React from 'react';
import { AbsoluteFill, interpolate, useCurrentFrame } from 'remotion';
import { colors, loadBrandFonts } from '../brand';
import { Backdrop } from '../components/Backdrop';
import { Captions, type Caption } from '../components/Captions';
import { EndCard, STORE_BADGES } from '../components/EndCard';
import { Phone, type CameraKey, type Highlight, type Segment, type Tap } from '../components/Phone';
import flow from '../../public/captures/v2-flow.json';
import unlocked from '../../public/captures/v2-unlocked.json';

loadBrandFonts();

/**
 * Video 2 — «الدرس مقفل» (the strongest feature: a lesson opens only after
 * the one before it is watched and its quiz passed).
 *
 * Every screen is a recording of the real app (capture/v2-locked-lesson.js).
 * Frame numbers below are video frames at 30 fps.
 */
/**
 * The scenes are timed to the narration (voiceover/02-locked-lesson.wav —
 * voiceover/02-locked-lesson.json lists where each sentence and pause falls).
 */
export const V2_FRAMES = 705;
const END = 576;

const FLOW = 'v2-flow.mp4';
const UNLOCKED = 'v2-unlocked.mp4';

const segments: Segment[] = [
  // Tap on a locked lesson → the app explains the condition.
  { at: 0, clip: FLOW, from: 88, frames: 129 },
  // Lesson 1 → tap → its page.
  { at: 129, clip: FLOW, from: 235, frames: 77, fade: 6 },
  // The lesson page: watched, quiz waiting → tap «إلى الاختبار».
  { at: 206, clip: FLOW, from: 366, frames: 37 },
  // Question 1 answered.
  { at: 243, clip: FLOW, from: 551, frames: 30, fade: 6 },
  // Question 3 answered.
  { at: 273, clip: FLOW, from: 686, frames: 36, fade: 5 },
  // Submit → result.
  { at: 309, clip: FLOW, from: 776, frames: 39, fade: 5 },
  // Back on the course: lesson 2 is open (the screen is still here, so the
  // stretch is held by playing its still part twice), then the whole path.
  { at: 348, clip: UNLOCKED, from: 90, frames: 62, fade: 6 },
  { at: 410, clip: UNLOCKED, from: 91, frames: 166 },
];

const camera: CameraKey[] = [
  { f: 0, x: 180, y: 505, zoom: 0.95 },
  { f: 40, x: 180, y: 522, zoom: 1.05 },
  { f: 124, x: 180, y: 526, zoom: 1.09 },
  { f: 148, x: 180, y: 372, zoom: 1.28 },
  { f: 190, x: 180, y: 372, zoom: 1.3 },
  { f: 202, x: 180, y: 502, zoom: 1.1 },
  { f: 224, x: 180, y: 502, zoom: 1.12 },
  { f: 238, x: 180, y: 488, zoom: 1.2 },
  { f: 251, x: 180, y: 292, zoom: 1.08 },
  { f: 305, x: 180, y: 306, zoom: 1.12 },
  { f: 313, x: 180, y: 380, zoom: 1.06 },
  { f: 319, x: 180, y: 380, zoom: 1.06 },
  { f: 331, x: 180, y: 300, zoom: 1.14 },
  { f: 346, x: 180, y: 300, zoom: 1.17 },
  { f: 356, x: 180, y: 420, zoom: 1.2 },
  { f: 406, x: 180, y: 432, zoom: 1.3 },
  { f: 440, x: 180, y: 425, zoom: 1.08 },
  { f: 500, x: 180, y: 372, zoom: 0.97 },
  { f: END, x: 180, y: 378, zoom: 1.01 },
];

const highlights: Highlight[] = [
  { from: 142, to: 190, x: 17, y: 322, width: 326, height: 98, radius: 6 },
  { from: 210, to: 238, x: 16, y: 415, width: 328, height: 78, radius: 14 },
  { from: 358, to: 406, x: 17, y: 397, width: 326, height: 73, radius: 6 },
];

const tapsOf = (clip: string, events: { frame: number; type?: string; x?: number; y?: number }[]): Tap[] =>
  events.filter((e) => e.type === 'tap').map((e) => ({ clip, frame: e.frame, x: e.x!, y: e.y! }));
const taps: Tap[] = [...tapsOf(FLOW, flow.events), ...tapsOf(UNLOCKED, unlocked.events)];

/** Subtitles — the narration, two to five words at a time, on the narrator's timing. */
const captions: Caption[] = [
  { from: 4, to: 50, text: 'هذا الدرس مقفل', accent: 'مقفل' },
  { from: 52, to: 127, text: 'ولن يُفتح إلا بشرط واحد', accent: 'بشرط واحد' },
  { from: 129, to: 200, text: 'أن تُتقن الدرس الذي قبله', accent: 'تُتقن' },
  { from: 205, to: 241, text: 'شاهِد الدرس' },
  { from: 243, to: 317, text: 'ثم انجح في اختباره القصير', accent: 'اختباره' },
  { from: 322, to: 343, text: 'نجحت؟' },
  { from: 345, to: 409, text: 'يُفتح لك الدرس التالي', accent: 'يُفتح' },
  { from: 414, to: 465, text: 'هكذا تبني علمك' },
  { from: 465, to: 503, text: 'درجةً درجة', accent: 'درجةً درجة' },
  { from: 503, to: END - 8, text: 'بلا قفز ولا ثغرات' },
];

export const V2LockedLesson: React.FC = () => {
  const frame = useCurrentFrame();
  // The phone fades away first; only then do the scrims lift and the end card arrive.
  const exit = interpolate(frame, [END - 10, END - 1], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
  const scrim = interpolate(frame, [END - 1, END + 8], [1, 0], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });

  return (
    <AbsoluteFill style={{ background: colors.navyDeep }}>
      <Backdrop drift={frame * 0.25} />
      {exit < 1 ? <Phone segments={segments} camera={camera} taps={taps} highlights={highlights} exit={exit} /> : null}

      {/* Top and bottom scrims: the phone rises out of the ground, and the
          subtitles get a calm surface (the lattice carries on under them). */}
      <AbsoluteFill style={{ opacity: scrim }}>
        <AbsoluteFill
          style={{
            background: `linear-gradient(180deg, rgba(20,36,58,0.96) 0%, rgba(20,36,58,0) 12%, rgba(20,36,58,0) 56%, ${colors.navyDeep} 65.5%)`,
          }}
        />
        <AbsoluteFill style={{ WebkitMaskImage: 'linear-gradient(180deg, transparent 60%, black 68%)', maskImage: 'linear-gradient(180deg, transparent 60%, black 68%)' }}>
          <Backdrop drift={frame * 0.25} />
        </AbsoluteFill>
      </AbsoluteFill>
      <Captions captions={captions} top={1270} />
      <EndCard from={END} line="علمٌ نافع · منهجٌ راسخ" cta="حمّل التطبيق وابدأ درسك الأول" badges={STORE_BADGES} />
    </AbsoluteFill>
  );
};
