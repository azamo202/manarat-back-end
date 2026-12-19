import React from 'react';
import { AbsoluteFill, Easing, interpolate, useCurrentFrame } from 'remotion';
import { colors } from '../brand';
import { Backdrop } from './Backdrop';
import { Captions, type Caption } from './Captions';
import { EndCard, STORE_BADGES } from './EndCard';
import { ANCHOR, K, Phone, cameraAt, type CameraKey, type Highlight, type Segment, type Tap } from './Phone';

/** The timeline written by voiceover/make-free-voiceover.py (voiceover/<name>.json). */
export type Voice = {
  frames: number;
  endCardFrame: number;
  captions: { from: number; to: number; text: string }[];
};

/**
 * A stretch where the stage is closed by the backdrop above the screen line
 * `below` (logical y of the recording) — the crop follows the camera. Used when
 * the part of the app screen above the subject should not be in the picture
 * (the lesson's video player, which is empty in the recordings).
 */
export type Band = { from: number; to: number; below: number };

/** Stage y of a line of the recorded screen, for a camera position. */
export const stageY = (cam: { y: number; zoom: number }, y: number) => ANCHOR.y - (cam.y - y) * K * cam.zoom;

const clamp = { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' } as const;

/** Taps recorded in a capture's .json, as the phone expects them. */
export const tapsOf = (clip: string, events: { frame: number; type?: string; x?: number; y?: number }[]): Tap[] =>
  events.filter((e) => e.type === 'tap').map((e) => ({ clip, frame: e.frame, x: e.x!, y: e.y! }));

/**
 * The shared stage of every reel: lattice ground, the phone with a recording of
 * the real app, subtitles on the narrator's timing, and the end card.
 */
export const Reel: React.FC<{
  voice: Voice;
  segments: Segment[];
  camera: CameraKey[];
  taps?: Tap[];
  highlights?: Highlight[];
  /** Frame the phone rises in at (0: it is there from the first frame). */
  phoneFrom?: number;
  bands?: Band[];
  /** Words to tint in a subtitle, by subtitle index. */
  accents?: Record<number, string>;
  /** Subtitles the opening art shows itself (they are left out of the subtitle band). */
  shownByArt?: number[];
  cta?: string;
  children?: React.ReactNode;
}> = ({ voice, segments, camera, taps = [], highlights = [], phoneFrom = 0, bands = [], accents = {}, shownByArt = [], cta = 'حمّل التطبيق وابدأ درسك الأول', children }) => {
  const frame = useCurrentFrame();
  const end = voice.endCardFrame;
  const enter = phoneFrom > 0 ? interpolate(frame, [phoneFrom, phoneFrom + 12], [0, 1], { ...clamp, easing: Easing.out(Easing.cubic) }) : 1;
  // The phone fades away first; only then do the scrims lift and the end card arrive.
  const exit = interpolate(frame, [end - 10, end - 1], [0, 1], clamp);
  const scrim = interpolate(frame, [end - 1, end + 8], [1, 0], clamp);
  const gone = Math.max(exit, 1 - enter);

  const captions: Caption[] = voice.captions
    .map((c, index) => ({ ...c, accent: accents[index], index }))
    .filter((c) => !shownByArt.includes(c.index))
    .map((c) => ({ ...c, to: Math.min(c.to, end - 8) }));

  return (
    <AbsoluteFill style={{ background: colors.navyDeep }}>
      <Backdrop drift={frame * 0.25} />
      {gone < 1 ? <Phone segments={segments} camera={camera} taps={taps} highlights={highlights} exit={gone} tapLife={9} /> : null}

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
        {bands.map((band, index) => {
          const on = interpolate(frame, [band.from, band.from + 8, band.to - 8, band.to], [0, 1, 1, 0], clamp);
          const height = Math.round(stageY(cameraAt(camera, frame), band.below));
          if (on <= 0 || height <= -36) return null;
          const mask = `linear-gradient(180deg, black ${height}px, transparent ${height + 36}px)`;
          return (
            <AbsoluteFill key={index} style={{ opacity: on, WebkitMaskImage: mask, maskImage: mask }}>
              <Backdrop drift={frame * 0.25} />
            </AbsoluteFill>
          );
        })}
      </AbsoluteFill>

      {children}
      <Captions captions={captions} top={1270} />
      <EndCard from={end} line="علمٌ نافع · منهجٌ راسخ" cta={cta} badges={STORE_BADGES} />
    </AbsoluteFill>
  );
};
