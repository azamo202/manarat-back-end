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
export const V2_FRAMES = 600;
const END = 492;

const FLOW = 'v2-flow.mp4';
const UNLOCKED = 'v2-unlocked.mp4';

const segments: Segment[] = [
  // Tap on a locked lesson → the app explains the condition.
  { at: 0, clip: FLOW, from: 95, frames: 102 },
  // Lesson 1 → tap → its page.
  { at: 102, clip: FLOW, from: 240, frames: 72, fade: 6 },
  // The lesson page: watched, quiz waiting → tap «إلى الاختبار».
  { at: 174, clip: FLOW, from: 366, frames: 32 },
  // Question 1 answered.
  { at: 206, clip: FLOW, from: 551, frames: 40, fade: 6 },
  // Question 3 answered.
  { at: 246, clip: FLOW, from: 686, frames: 42, fade: 5 },
  // Submit → result.
  { at: 288, clip: FLOW, from: 776, frames: 42, fade: 5 },
  // Back on the course: lesson 2 is open, then the whole path.
  { at: 330, clip: UNLOCKED, from: 90, frames: 166, fade: 6 },
];

const camera: CameraKey[] = [
  { f: 0, x: 180, y: 505, zoom: 0.95 },
  { f: 34, x: 180, y: 522, zoom: 1.05 },
  { f: 98, x: 180, y: 526, zoom: 1.09 },
  { f: 122, x: 180, y: 372, zoom: 1.28 },
  { f: 158, x: 180, y: 372, zoom: 1.3 },
  { f: 170, x: 180, y: 502, zoom: 1.1 },
  { f: 190, x: 180, y: 502, zoom: 1.12 },
  { f: 202, x: 180, y: 488, zoom: 1.2 },
  { f: 214, x: 180, y: 292, zoom: 1.08 },
  { f: 284, x: 180, y: 306, zoom: 1.12 },
  { f: 292, x: 180, y: 380, zoom: 1.06 },
  { f: 298, x: 180, y: 380, zoom: 1.06 },
  { f: 310, x: 180, y: 300, zoom: 1.14 },
  { f: 328, x: 180, y: 300, zoom: 1.17 },
  { f: 338, x: 180, y: 420, zoom: 1.2 },
  { f: 380, x: 180, y: 432, zoom: 1.3 },
  { f: 404, x: 180, y: 425, zoom: 1.08 },
  { f: 452, x: 180, y: 372, zoom: 0.97 },
  { f: END, x: 180, y: 378, zoom: 1.01 },
];

const highlights: Highlight[] = [
  { from: 114, to: 158, x: 17, y: 322, width: 326, height: 98, radius: 6 },
  { from: 178, to: 204, x: 16, y: 415, width: 328, height: 78, radius: 14 },
  { from: 340, to: 384, x: 17, y: 397, width: 326, height: 73, radius: 6 },
];

const tapsOf = (clip: string, events: { frame: number; type?: string; x?: number; y?: number }[]): Tap[] =>
  events.filter((e) => e.type === 'tap').map((e) => ({ clip, frame: e.frame, x: e.x!, y: e.y! }));
const taps: Tap[] = [...tapsOf(FLOW, flow.events), ...tapsOf(UNLOCKED, unlocked.events)];

/** Subtitles — the narration, two to five words at a time. */
const captions: Caption[] = [
  { from: 4, to: 50, text: 'هذا الدرس مقفل', accent: 'مقفل' },
  { from: 52, to: 102, text: 'ولن يُفتح إلا بشرط واحد', accent: 'بشرط واحد' },
  { from: 104, to: 168, text: 'أن تُتقن الدرس الذي قبله', accent: 'تُتقن' },
  { from: 170, to: 206, text: 'شاهِد الدرس' },
  { from: 208, to: 288, text: 'ثم اجتز اختباره القصير', accent: 'اختباره' },
  { from: 290, to: 328, text: 'نجحت؟' },
  { from: 330, to: 384, text: 'يُفتح لك الدرس التالي', accent: 'يُفتح' },
  { from: 386, to: 432, text: 'هكذا تبني علمك' },
  { from: 432, to: 462, text: 'درجةً درجة', accent: 'درجةً درجة' },
  { from: 462, to: END - 8, text: 'بلا قفز ولا ثغرات' },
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
