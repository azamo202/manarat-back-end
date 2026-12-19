import React from 'react';
import { Easing, OffthreadVideo, Sequence, interpolate, staticFile, useCurrentFrame } from 'remotion';
import { colors } from '../brand';

/** Logical size of the recorded screen (capture/lib.js → VIEW). */
export const SCREEN = { width: 360, height: 780 };
/** Stage pixels per logical pixel at zoom 1. */
export const K = 800 / SCREEN.width;
/** Stage point the camera keeps its focus on. */
export const ANCHOR = { x: 540, y: 650 };
const BEZEL = 16;

/** A stretch of a recorded clip played at a place in the video. */
export type Segment = {
  /** Video frame where the stretch starts. */
  at: number;
  /** File in public/captures. */
  clip: string;
  /** First frame of the recording to show. */
  from: number;
  /** How many frames to play. */
  frames: number;
  /** Cross-fade from the previous stretch, in frames. */
  fade?: number;
  /** Playback speed of the recording (default 1). */
  rate?: number;
};

/** Where the camera looks (logical screen coordinates) and how close. */
export type CameraKey = { f: number; x: number; y: number; zoom: number };

/** A finger tap in a recording (from the capture's .json). */
export type Tap = { clip: string; frame: number; x: number; y: number };

/** A brass outline around a part of the screen. */
export type Highlight = { from: number; to: number; x: number; y: number; width: number; height: number; radius?: number };

const ease = Easing.bezier(0.45, 0, 0.2, 1);

export const cameraAt = (keys: CameraKey[], frame: number) => {
  if (frame <= keys[0].f) return keys[0];
  for (let i = 1; i < keys.length; i++) {
    const a = keys[i - 1];
    const b = keys[i];
    if (frame <= b.f) {
      const t = ease((frame - a.f) / Math.max(1, b.f - a.f));
      return { f: frame, x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, zoom: a.zoom + (b.zoom - a.zoom) * t };
    }
  }
  return keys[keys.length - 1];
};

const TapRing: React.FC<{ x: number; y: number; age: number; life: number }> = ({ x, y, age, life }) => {
  const t = Math.min(1, Math.max(0, age / life));
  const size = interpolate(t, [0, 1], [46, 150], { easing: Easing.out(Easing.cubic) });
  const opacity = interpolate(t, [0, 0.15, 1], [0, 1, 0]);
  return (
    <div
      style={{
        position: 'absolute',
        left: x * K - size / 2,
        top: y * K - size / 2,
        width: size,
        height: size,
        borderRadius: '50%',
        border: `7px solid ${colors.brass}`,
        background: 'rgba(217, 190, 148, 0.28)',
        opacity,
      }}
    />
  );
};

export const Phone: React.FC<{
  segments: Segment[];
  camera: CameraKey[];
  taps?: Tap[];
  highlights?: Highlight[];
  /** 0 → on stage, 1 → gone (used for the exit). */
  exit?: number;
  /** Frames a tap's ring lasts. Short when taps change the page, so the ring is gone before the new page is up. */
  tapLife?: number;
}> = ({ segments, camera, taps = [], highlights = [], exit = 0, tapLife = 16 }) => {
  const frame = useCurrentFrame();
  const cam = cameraAt(camera, frame);
  const left = ANCHOR.x - cam.x * K * cam.zoom;
  const top = ANCHOR.y - cam.y * K * cam.zoom + exit * 40;

  const width = SCREEN.width * K;
  const height = SCREEN.height * K;

  return (
    <div
      style={{
        position: 'absolute',
        left: 0,
        top: 0,
        width,
        height,
        transformOrigin: '0 0',
        transform: `translate(${left}px, ${top}px) scale(${cam.zoom})`,
        opacity: 1 - exit,
      }}
    >
      {/* Body of the phone: a plain bezel, no invented status bar or buttons. */}
      <div
        style={{
          position: 'absolute',
          inset: -BEZEL,
          borderRadius: 74,
          background: '#0A1019',
          boxShadow: `0 0 0 2px rgba(217,190,148,0.28), 0 50px 120px rgba(0,0,0,0.55)`,
        }}
      />
      <div style={{ position: 'absolute', inset: 0, borderRadius: 58, overflow: 'hidden', background: colors.parchment }}>
        {segments.map((segment, index) => {
          const fade = segment.fade ?? 0;
          const local = frame - segment.at;
          const next = segments[index + 1];
          // Stay mounted until the next stretch has fully faded in.
          const until = next ? next.at - segment.at + (next.fade ?? 0) : segment.frames;
          if (local < 0 || local >= until) return null;
          const opacity = fade > 0 ? interpolate(local, [0, fade], [0, 1], { extrapolateRight: 'clamp' }) : 1;
          return (
            <div key={index} style={{ position: 'absolute', inset: 0, opacity }}>
              <Sequence from={segment.at} layout="none">
                <OffthreadVideo
                  src={staticFile('captures/' + segment.clip)}
                  trimBefore={segment.from}
                  playbackRate={segment.rate ?? 1}
                  muted
                  style={{ width, height, display: 'block' }}
                />
              </Sequence>
            </div>
          );
        })}

        {highlights.map((h, index) => {
          if (frame < h.from || frame > h.to) return null;
          const appear = interpolate(frame, [h.from, h.from + 8], [0, 1], { extrapolateRight: 'clamp', easing: Easing.out(Easing.cubic) });
          const leave = interpolate(frame, [h.to - 6, h.to], [1, 0], { extrapolateLeft: 'clamp' });
          const grow = interpolate(appear, [0, 1], [10, 0]);
          return (
            <div
              key={index}
              style={{
                position: 'absolute',
                left: h.x * K - grow,
                top: h.y * K - grow,
                width: h.width * K + grow * 2,
                height: h.height * K + grow * 2,
                borderRadius: (h.radius ?? 14) * K,
                border: `6px solid ${colors.brass}`,
                boxShadow: `0 0 0 10px rgba(169,130,79,0.18)`,
                opacity: appear * leave,
              }}
            />
          );
        })}

        {segments.flatMap((segment, index) => {
          const local = frame - segment.at;
          if (local < 0 || local >= segment.frames) return [];
          const source = segment.from + local * (segment.rate ?? 1);
          return taps
            .filter((tap) => tap.clip === segment.clip && source >= tap.frame - 1 && source <= tap.frame + tapLife * (segment.rate ?? 1))
            .map((tap, i) => <TapRing key={`${index}-${i}`} x={tap.x} y={tap.y} age={(source - tap.frame) / (segment.rate ?? 1) + 1} life={tapLife} />);
        })}
      </div>
    </div>
  );
};
