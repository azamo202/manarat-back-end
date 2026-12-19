import React from 'react';
import { loadBrandFonts } from '../brand';
import { Cover } from '../components/Cover';
import { BigLines, ClipMark, Scrap, StalledPath } from '../components/Opening';
import type { CameraKey, Highlight, Segment } from '../components/Phone';
import { Reel, tapsOf, type Band, type Voice } from '../components/Reel';
import home from '../../public/captures/v1-home.json';
import voice from '../../voiceover/01-resume.json';

loadBrandFonts();

/**
 * Video 1 — «أين توقفت؟» (problem → solution: lessons scattered and left
 * unfinished → an ordered path that keeps your place).
 *
 * Screens: capture/v1-resume.js. Timing: voiceover/01-resume.json — `t(i)` is
 * the frame where subtitle i starts.
 */
const vo: Voice = voice;
export const V1_FRAMES = vo.frames;
const t = (i: number) => vo.captions[i].from;
const END = vo.endCardFrame;

const COURSE = 'v1-course.mp4';
const HOME = 'v1-home.mp4';

/** The phone rises in with «في منارة التوحيد والسنة». */
const PHONE = t(5) - 6;
/** «وتقدّمك يُحفظ تلقائيًا» → the lesson page. */
const SAVED = t(8);
/** «تفتح التطبيق» → the home screen. */
const OPEN = t(9) - 2;
/** The tap on «تابع من حيث توقفت» (recording frame 105). */
const TAP = t(10) + 4;

const segments: Segment[] = [
  // The course's ordered lessons; the page scrolls on «درسًا بعد درس»
  // (recording frame 171). The screen is still before that, so it is held.
  { at: PHONE, clip: COURSE, from: 90, frames: t(7) - 90 - PHONE },
  { at: t(7) - 90, clip: COURSE, from: 81, frames: SAVED - (t(7) - 90) },
  // Lesson 2, left part-way: «41% تمت مشاهدته».
  { at: SAVED, clip: HOME, from: 200, frames: OPEN - SAVED },
  // Home → tap the «تابع من حيث توقفت» card → the same lesson.
  { at: OPEN, clip: HOME, from: 105 - (TAP - OPEN), frames: END - OPEN },
];

const camera: CameraKey[] = [
  { f: PHONE, x: 180, y: 420, zoom: 0.98 },
  { f: t(6) - 4, x: 180, y: 425, zoom: 1.04 },
  { f: t(6) + 14, x: 180, y: 430, zoom: 1.2 },
  { f: t(7), x: 180, y: 432, zoom: 1.22 },
  { f: t(7) + 40, x: 180, y: 395, zoom: 0.95 },
  { f: SAVED - 1, x: 180, y: 395, zoom: 0.96 },
  { f: SAVED, x: 180, y: 395, zoom: 1.24 },
  { f: OPEN - 1, x: 180, y: 395, zoom: 1.3 },
  { f: OPEN, x: 180, y: 300, zoom: 0.95 },
  { f: OPEN + 14, x: 180, y: 310, zoom: 0.97 },
  { f: OPEN + 34, x: 180, y: 500, zoom: 1.2 },
  { f: TAP + 12, x: 180, y: 500, zoom: 1.2 },
  { f: TAP + 30, x: 180, y: 395, zoom: 1.28 },
  { f: END, x: 180, y: 395, zoom: 1.31 },
];

/** The lesson page is cropped just under its (empty) video player. */
const bands: Band[] = [
  { from: SAVED - 8, to: OPEN + 8, below: 260 },
  { from: TAP, to: END + 20, below: 260 },
];

const highlights: Highlight[] = [
  { from: SAVED + 10, to: OPEN - 4, x: 134, y: 273, width: 216, height: 30, radius: 15 },
  { from: OPEN + 30, to: TAP + 2, x: 16, y: 473, width: 328, height: 110, radius: 16 },
  { from: TAP + 32, to: END - 10, x: 134, y: 273, width: 216, height: 30, radius: 15 },
];

const taps = tapsOf(HOME, home.events);

export const V1Resume: React.FC = () => (
  <Reel
    voice={vo}
    segments={segments}
    camera={camera}
    taps={taps}
    highlights={highlights}
    phoneFrom={PHONE}
    bands={bands}
    shownByArt={[0, 1]}
    accents={{ 4: 'تنسى', 6: 'مرتّبة', 8: 'يُحفظ تلقائيًا', 10: 'من حيث توقفت' }}
  >
    {/* The question, and a series begun and left. */}
    <BigLines
      out={t(2) - 8}
      top={450}
      lines={[
        { from: t(0), text: 'كم سلسلةَ دروسٍ' },
        { from: t(0) + 38, text: 'بدأتَها' },
        { from: t(1), text: 'ولم تُكملها؟', soft: true },
      ]}
    />
    <StalledPath from={t(0) + 6} out={t(2) - 8} top={1100} />

    {/* «مقطعٌ هنا، ومقطعٌ هناك» — clips left part-way, drifting apart. */}
    <Scrap x={690} y={520} width={420} height={262} rotate={5} from={t(2)} lose={t(4)} drift={[150, -110]} out={PHONE + 2}>
      <ClipMark watched={0.3} />
    </Scrap>
    <Scrap x={390} y={800} width={420} height={262} rotate={-6} from={t(3)} lose={t(4) + 4} drift={[-170, 40]} out={PHONE + 4}>
      <ClipMark watched={0.62} />
    </Scrap>
    <Scrap x={700} y={1040} width={360} height={226} rotate={3} from={t(3) + 20} lose={t(4) + 8} drift={[140, 110]} out={PHONE + 6}>
      <ClipMark watched={0.12} />
    </Scrap>
  </Reel>
);

export const V1Cover: React.FC = () => (
  <Cover
    clip={HOME}
    frame={60}
    camera={{ x: 180, y: 470, zoom: 1.2 }}
    highlights={[{ x: 16, y: 473, width: 328, height: 110, radius: 16 }]}
    title="أين توقفت؟"
    accent="توقفت؟"
    subtitle="تطبيقٌ يحفظ مكانك في كل درس"
  />
);
