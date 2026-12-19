import React from 'react';
import { loadBrandFonts } from '../brand';
import { Cover } from '../components/Cover';
import { StepDots } from '../components/Opening';
import type { CameraKey, Highlight, Segment } from '../components/Phone';
import { Reel, tapsOf, type Band, type Voice } from '../components/Reel';
import quiz from '../../public/captures/v4-quiz.json';
import voice from '../../voiceover/04-quiz.json';

loadBrandFonts();

/**
 * Video 4 — «هل فهمتَ الدرس فعلًا؟» (how to: the lesson's quiz in three steps).
 *
 * One recording (capture/v4-quiz.js) cut to the narration
 * (voiceover/04-quiz.json); waits between the taps are trimmed.
 */
const vo: Voice = voice;
export const V4_FRAMES = vo.frames;
const t = (i: number) => vo.captions[i].from;
const END = vo.endCardFrame;

const QUIZ = 'v4-quiz.mp4';

/** Taps, as video frames (their recording frames are in v4-quiz.json). */
const OPEN = t(3) + 8; // «إلى الاختبار» — recording frame 90
const START = t(4) + 8; // «ابدأ الاختبار» — 208
const ANSWER = t(5) - 2; // question 1
const SUBMIT = t(7) - 4; // «تسليم» — 593
const RESULT = t(8) - 6;
const REVIEW = t(9) - 4;

const segments: Segment[] = [
  // The watched lesson and its quiz card (a still screen, held).
  { at: 0, clip: QUIZ, from: 8, frames: 80 },
  { at: 80, clip: QUIZ, from: 8, frames: OPEN - 33 - 80 },
  // Tap «إلى الاختبار» → the quiz page.
  { at: OPEN - 33, clip: QUIZ, from: 57, frames: START - 11 - (OPEN - 33) },
  // Tap «ابدأ الاختبار» → confirm → question 1.
  { at: START - 11, clip: QUIZ, from: 197, frames: ANSWER - (START - 11) },
  // The three questions are answered.
  { at: ANSWER, clip: QUIZ, from: 312, frames: 58, fade: 5 },
  { at: ANSWER + 58, clip: QUIZ, from: 414, frames: 40, fade: 5 },
  { at: ANSWER + 98, clip: QUIZ, from: 497, frames: SUBMIT - (ANSWER + 98), fade: 5 },
  // «تسليم» → confirm → the result.
  { at: SUBMIT, clip: QUIZ, from: 585, frames: 24 },
  { at: SUBMIT + 24, clip: QUIZ, from: 620, frames: REVIEW - (SUBMIT + 24) },
  // The answers reviewed, each with its explanation.
  { at: REVIEW, clip: QUIZ, from: 930, frames: END - REVIEW, fade: 6 },
];

const camera: CameraKey[] = [
  { f: 0, x: 180, y: 395, zoom: 1.24 },
  { f: t(1) - 2, x: 180, y: 395, zoom: 1.3 },
  { f: t(2) - 6, x: 180, y: 398, zoom: 1.3 },
  { f: t(2) + 12, x: 180, y: 432, zoom: 1.3 },
  { f: OPEN, x: 180, y: 436, zoom: 1.32 },
  { f: OPEN + 14, x: 180, y: 330, zoom: 1.0 },
  { f: t(4) - 6, x: 180, y: 338, zoom: 1.02 },
  { f: t(4) + 8, x: 180, y: 480, zoom: 1.15 },
  { f: START + 4, x: 180, y: 480, zoom: 1.15 },
  { f: START + 18, x: 180, y: 410, zoom: 1.15 },
  { f: START + 42, x: 180, y: 410, zoom: 1.17 },
  { f: START + 54, x: 180, y: 205, zoom: 1.05 },
  { f: t(6) - 4, x: 180, y: 205, zoom: 1.06 },
  { f: t(6) + 12, x: 172, y: 188, zoom: 1.12 },
  { f: SUBMIT - 10, x: 172, y: 188, zoom: 1.13 },
  { f: SUBMIT, x: 180, y: 590, zoom: 1.0 },
  { f: SUBMIT + 9, x: 180, y: 590, zoom: 1.0 },
  { f: SUBMIT + 20, x: 180, y: 400, zoom: 1.1 },
  { f: RESULT + 12, x: 180, y: 400, zoom: 1.1 },
  { f: RESULT + 26, x: 180, y: 300, zoom: 1.15 },
  { f: REVIEW - 1, x: 180, y: 300, zoom: 1.18 },
  { f: REVIEW, x: 180, y: 320, zoom: 1.12 },
  { f: END, x: 180, y: 336, zoom: 1.18 },
];

/** The lesson page is cropped just under its (empty) video player. */
const bands: Band[] = [{ from: -20, to: OPEN + 12, below: 260 }];

const highlights: Highlight[] = [
  // «مكتمل».
  { from: 6, to: t(1) - 2, x: 184, y: 274, width: 74, height: 28, radius: 14 },
  // The lesson's quiz card.
  { from: t(2) + 14, to: OPEN - 2, x: 16, y: 415, width: 328, height: 78, radius: 14 },
  // «ابدأ الاختبار».
  { from: t(4) + 2, to: START + 2, x: 216, y: 548, width: 128, height: 48, radius: 12 },
  // The cloud mark: answers are saved as you go.
  { from: t(6) + 6, to: SUBMIT - 6, x: 9, y: 11, width: 34, height: 34, radius: 17 },
  // «الشرح».
  { from: REVIEW + 26, to: END - 10, x: 20, y: 352, width: 320, height: 100, radius: 12 },
];

const taps = tapsOf(QUIZ, quiz.events);

export const V4Quiz: React.FC = () => (
  <Reel
    voice={vo}
    segments={segments}
    camera={camera}
    taps={taps}
    highlights={highlights}
    bands={bands}
    cta="حمّل التطبيق واختبر فهمك"
    accents={{ 1: 'فعلًا؟', 2: 'باختبار قصير', 3: 'أولًا:', 5: 'ثانيًا:', 6: 'محفوظة تلقائيًا', 7: 'ثالثًا:', 9: 'شرح' }}
  >
    <StepDots steps={[t(3), t(5), t(7)]} from={t(3) - 6} out={END - 8} top={1236} />
  </Reel>
);

export const V4Cover: React.FC = () => (
  <Cover
    clip={QUIZ}
    frame={740}
    camera={{ x: 180, y: 300, zoom: 1.15 }}
    title="هل فهمتَ الدرس فعلًا؟"
    accent="فعلًا؟"
    subtitle="اختبارٌ قصير بعد كل درس"
    size={104}
  />
);
