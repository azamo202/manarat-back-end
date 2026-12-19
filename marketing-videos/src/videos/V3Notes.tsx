import React from 'react';
import { loadBrandFonts } from '../brand';
import { Cover } from '../components/Cover';
import { BigLines, Ruled, Scrap } from '../components/Opening';
import type { CameraKey, Highlight, Segment } from '../components/Phone';
import { Reel, tapsOf, type Voice } from '../components/Reel';
import notes from '../../public/captures/v3-notes.json';
import back from '../../public/captures/v3-return.json';
import voice from '../../voiceover/03-notes.json';

loadBrandFonts();

/**
 * Video 3 — «دفتر لكل درس» (the old way against the app: loose papers →
 * a notebook inside every lesson, saved as you write).
 *
 * Screens: capture/v3-notes.js. Timing: voiceover/03-notes.json.
 */
const vo: Voice = voice;
export const V3_FRAMES = vo.frames;
const t = (i: number) => vo.captions[i].from;
const END = vo.endCardFrame;

const NOTES = 'v3-notes.mp4';
const BACK = 'v3-return.mp4';

/** The phone rises in with «واليوم». */
const PHONE = t(4) - 6;
/** Typing starts (recording frame 150) a little into «تكتب الفائدة». */
const TYPE = PHONE + 138;
/** Typing is shown faster than it was recorded, so «تم الحفظ» lands on «فتُحفظ تلقائيًا». */
const RATE = 1.6;
/** «وتعود إليها متى شئت» → back from the course page. */
const RETURN = t(8) - 4;
/** In the reopened lesson, the scroll down to the notebook. */
const DOWN = RETURN + 34;

const segments: Segment[] = [
  // The lesson page scrolls to «ملاحظاتي»; a tap puts the cursor in the notebook.
  { at: PHONE, clip: NOTES, from: 12, frames: 138 },
  // A benefit is typed; the badge goes «جارٍ الحفظ…» → «تم الحفظ».
  { at: TYPE, clip: NOTES, from: 150, frames: RETURN - TYPE, rate: RATE },
  // Later: the course page → lesson 1 again…
  { at: RETURN, clip: BACK, from: 105, frames: 34 },
  // …and the note is where it was left.
  { at: DOWN, clip: BACK, from: 199, frames: END - DOWN },
];

/** Video frame at which a frame of the typing stretch is shown. */
const typed = (source: number) => Math.round(TYPE + (source - 150) / RATE);

// The camera stays low enough on the lesson page that its (empty) video
// player is above the frame, and the phone's lower edge below it.
const camera: CameraKey[] = [
  { f: PHONE, x: 180, y: 530, zoom: 1.15 },
  { f: t(5) + 30, x: 180, y: 540, zoom: 1.16 },
  { f: TYPE - 10, x: 180, y: 540, zoom: 1.17 },
  { f: TYPE + 12, x: 180, y: 556, zoom: 1.24 },
  { f: t(7) - 6, x: 180, y: 556, zoom: 1.26 },
  { f: t(7) + 12, x: 180, y: 545, zoom: 1.3 },
  { f: RETURN - 1, x: 180, y: 545, zoom: 1.32 },
  { f: RETURN, x: 180, y: 522, zoom: 1.1 },
  { f: DOWN + 6, x: 180, y: 524, zoom: 1.12 },
  { f: DOWN + 24, x: 180, y: 556, zoom: 1.22 },
  { f: END, x: 180, y: 556, zoom: 1.26 },
];

const highlights: Highlight[] = [
  // «تم الحفظ» (recording frame 296).
  { from: typed(298), to: RETURN - 2, x: 22, y: 447, width: 94, height: 30, radius: 15 },
  // The note, back in its place.
  { from: t(9), to: END - 10, x: 86, y: 521, width: 228, height: 36, radius: 8 },
];

const taps = [...tapsOf(NOTES, notes.events), ...tapsOf(BACK, back.events)];

export const V3Notes: React.FC = () => (
  <Reel
    voice={vo}
    segments={segments}
    camera={camera}
    taps={taps}
    highlights={highlights}
    phoneFrom={PHONE}
    shownByArt={[0]}
    accents={{ 3: 'تضيع', 5: 'دفتره', 7: 'فتُحفظ تلقائيًا', 9: 'مكانها' }}
  >
    <BigLines
      out={t(1) - 8}
      top={520}
      lines={[
        { from: t(0), text: 'أين فوائد درس' },
        { from: t(0) + 42, text: 'الأسبوع الماضي؟', soft: true },
      ]}
    />

    {/* «ورقةٌ هنا، وملاحظةٌ هناك» — loose sheets that drift off and are lost. */}
    <Scrap x={690} y={560} width={330} height={420} rotate={5} from={t(1) + 16} lose={t(3)} drift={[170, -90]} out={PHONE + 2}>
      <Ruled lines={5} />
    </Scrap>
    <Scrap x={380} y={880} width={300} height={300} rotate={-8} from={t(2)} lose={t(3) + 3} drift={[-180, 70]} out={PHONE + 4}>
      <Ruled lines={3} inset={40} gap={58} />
    </Scrap>
    <Scrap x={730} y={1050} width={240} height={200} rotate={9} from={t(2) + 22} lose={t(3) + 6} drift={[120, 130]} out={PHONE + 6}>
      <Ruled lines={2} inset={34} gap={50} />
    </Scrap>
  </Reel>
);

export const V3Cover: React.FC = () => (
  <Cover
    clip={NOTES}
    frame={400}
    camera={{ x: 180, y: 560, zoom: 1.22 }}
    highlights={[{ x: 22, y: 447, width: 94, height: 30, radius: 15 }]}
    title="دفترٌ لكل درس"
    accent="دفترٌ"
    subtitle="فوائدك تُحفظ وأنت تكتب"
  />
);
