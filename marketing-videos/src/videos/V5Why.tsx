import React from 'react';
import { loadBrandFonts } from '../brand';
import { Cover } from '../components/Cover';
import { BigLines } from '../components/Opening';
import type { CameraKey, Highlight, Segment } from '../components/Phone';
import { Reel, type Voice } from '../components/Reel';
import voice from '../../voiceover/05-why.json';

loadBrandFonts();

/**
 * Video 5 — «من أين تبدأ طلب العلم؟» (why this app: an ordered path, video
 * lessons, a notebook and a quiz in one free app — then the download call).
 *
 * Screens: stretches of the other videos' recordings plus capture/v5-why.js.
 * Timing: voiceover/05-why.json.
 */
const vo: Voice = voice;
export const V5_FRAMES = vo.frames;
const t = (i: number) => vo.captions[i].from;
const END = vo.endCardFrame;

/** The phone rises in just before «من منهج مرتّب». */
const PHONE = t(1) - 6;
const CATALOG = t(3) - 2;
const NOTEBOOK = t(4) - 2;
const RESULT = t(5) - 2;
const HOME = t(6) - 2;

const segments: Segment[] = [
  // The course's lessons in order; the page scrolls on «درسًا بعد درس» (recording frame 171).
  { at: PHONE, clip: 'v1-course.mp4', from: 171 - (t(2) + 2 - PHONE), frames: CATALOG - PHONE },
  // The catalogue of courses.
  { at: CATALOG, clip: 'v5-catalog.mp4', from: 10, frames: NOTEBOOK - CATALOG },
  // A lesson's notebook, saved.
  { at: NOTEBOOK, clip: 'v3-notes.mp4', from: 340, frames: RESULT - NOTEBOOK },
  // A quiz result.
  { at: RESULT, clip: 'v4-quiz.mp4', from: 645, frames: HOME - RESULT },
  // The home screen as a visitor sees it: «منصة علمية مجانية» (a still screen, held).
  { at: HOME, clip: 'v5-guest-home.mp4', from: 12, frames: 70 },
  { at: HOME + 70, clip: 'v5-guest-home.mp4', from: 14, frames: END - (HOME + 70) },
];

const camera: CameraKey[] = [
  { f: PHONE, x: 180, y: 425, zoom: 1.0 },
  { f: t(2), x: 180, y: 430, zoom: 1.14 },
  { f: t(2) + 44, x: 180, y: 395, zoom: 0.95 },
  { f: CATALOG - 1, x: 180, y: 395, zoom: 0.96 },
  { f: CATALOG, x: 180, y: 232, zoom: 1.05 },
  { f: NOTEBOOK - 1, x: 180, y: 250, zoom: 1.12 },
  { f: NOTEBOOK, x: 180, y: 545, zoom: 1.18 },
  { f: RESULT - 1, x: 180, y: 545, zoom: 1.24 },
  { f: RESULT, x: 180, y: 300, zoom: 1.1 },
  { f: HOME - 1, x: 180, y: 300, zoom: 1.17 },
  { f: HOME, x: 180, y: 300, zoom: 0.95 },
  { f: t(7) - 8, x: 180, y: 290, zoom: 1.0 },
  { f: t(7) + 8, x: 186, y: 215, zoom: 1.28 },
  { f: END, x: 186, y: 215, zoom: 1.31 },
];

const highlights: Highlight[] = [
  // «منصة علمية مجانية».
  { from: t(7) + 6, to: END - 10, x: 222, y: 100, width: 123, height: 30, radius: 15 },
];

export const V5Why: React.FC = () => (
  <Reel
    voice={vo}
    segments={segments}
    camera={camera}
    highlights={highlights}
    phoneFrom={PHONE}
    shownByArt={[0]}
    accents={{ 1: 'مرتّب', 3: 'مرئية', 4: 'ودفتر', 5: 'واختبار', 6: 'واحد', 7: 'ومجانًا' }}
  >
    <BigLines
      out={PHONE - 6}
      top={560}
      size={144}
      lines={[
        { from: t(0), text: 'من أين تبدأ' },
        { from: t(0) + 30, text: 'طلب العلم؟', soft: true },
      ]}
    />
  </Reel>
);

export const V5Cover: React.FC = () => (
  <Cover
    clip="v5-guest-home.mp4"
    frame={40}
    camera={{ x: 180, y: 300, zoom: 1.0 }}
    title="من أين تبدأ طلب العلم؟"
    accent="العلم؟"
    subtitle="منهجٌ مرتّب، درسًا بعد درس"
    size={122}
  />
);
