import React from 'react';
import { Easing, interpolate, useCurrentFrame } from 'remotion';
import { colors, fonts } from '../brand';

const clamp = { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' } as const;
const ease = Easing.out(Easing.cubic);

/** A line of the opening question: it rises in at `from`. */
export type BigLine = { from: number; text: string; soft?: boolean };

/**
 * The opening question, set large in the app's display face (Amiri) — the
 * subtitle of the first seconds, drawn as the picture itself.
 */
export const BigLines: React.FC<{ lines: BigLine[]; out: number; top?: number; size?: number }> = ({ lines, out, top = 500, size = 132 }) => {
  const frame = useCurrentFrame();
  if (frame >= out + 8) return null;
  const leave = interpolate(frame, [out, out + 8], [1, 0], clamp);
  return (
    <div dir="rtl" lang="ar" style={{ position: 'absolute', top, left: 80, right: 80, textAlign: 'center', opacity: leave, transform: `translateY(${(1 - leave) * -30}px)` }}>
      {lines.map((line, i) => {
        const t = interpolate(frame, [line.from, line.from + 10], [0, 1], { ...clamp, easing: ease });
        return (
          <div
            key={i}
            style={{
              fontFamily: fonts.display,
              fontWeight: 700,
              fontSize: size,
              lineHeight: 1.45,
              color: line.soft ? colors.brassSoft : colors.white,
              opacity: t,
              transform: `translateY(${(1 - t) * 40}px)`,
            }}
          >
            {line.text}
          </div>
        );
      })}
    </div>
  );
};

/** A plain outlined card that pops in, then drifts off and fades — the «before» of a comparison. */
export const Scrap: React.FC<{
  x: number;
  y: number;
  width: number;
  height: number;
  rotate: number;
  from: number;
  /** Frame it starts to drift away, and where to (px). */
  lose: number;
  drift: [number, number];
  out: number;
  children?: React.ReactNode;
}> = ({ x, y, width, height, rotate, from, lose, drift, out, children }) => {
  const frame = useCurrentFrame();
  if (frame < from || frame >= out) return null;
  const pop = interpolate(frame, [from, from + 9], [0, 1], { ...clamp, easing: Easing.out(Easing.back(1.4)) });
  const lost = interpolate(frame, [lose, out], [0, 1], { ...clamp, easing: Easing.in(Easing.quad) });
  return (
    <div
      style={{
        position: 'absolute',
        left: x - width / 2 + drift[0] * lost,
        top: y - height / 2 + drift[1] * lost,
        width,
        height,
        borderRadius: 26,
        border: `4px solid ${colors.brassSoft}`,
        background: 'rgba(247,244,237,0.06)',
        opacity: Math.min(1, pop) * (1 - lost),
        transform: `rotate(${rotate + lost * (rotate > 0 ? 9 : -9)}deg) scale(${0.7 + 0.3 * pop})`,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
      }}
    >
      {children}
    </div>
  );
};

/** Ruled lines, as on a sheet of paper. */
export const Ruled: React.FC<{ lines: number; inset?: number; gap?: number }> = ({ lines, inset = 44, gap = 52 }) => (
  <div style={{ position: 'absolute', left: inset, right: inset, top: inset + 10 }}>
    {Array.from({ length: lines }, (_, i) => (
      <div key={i} style={{ height: 5, borderRadius: 3, marginBottom: gap, width: i === lines - 1 ? '55%' : '100%', marginInlineStart: 'auto', background: 'rgba(217,190,148,0.55)' }} />
    ))}
  </div>
);

/** A video clip, reduced to its outline: a play mark and a bar stopped part-way. */
export const ClipMark: React.FC<{ watched: number }> = ({ watched }) => (
  <>
    <svg width={86} height={96} viewBox="0 0 86 96" style={{ marginBottom: 34 }}>
      <path d="M10 8 L78 48 L10 88 Z" fill="none" stroke={colors.brassSoft} strokeWidth={7} strokeLinejoin="round" />
    </svg>
    <div style={{ position: 'absolute', left: 36, right: 36, bottom: 34, height: 10, borderRadius: 5, background: 'rgba(217,190,148,0.25)' }}>
      <div style={{ position: 'absolute', left: 0, top: 0, bottom: 0, width: `${watched * 100}%`, borderRadius: 5, background: colors.brass }} />
    </div>
  </>
);

/**
 * A series begun and left: a row of lessons (first on the right) where the
 * first two fill, the line creeps toward the third and stops.
 */
export const StalledPath: React.FC<{ from: number; out: number; top: number }> = ({ from, out, top }) => {
  const frame = useCurrentFrame();
  if (frame < from || frame >= out + 8) return null;
  const leave = interpolate(frame, [out, out + 8], [1, 0], clamp);
  const count = 6;
  const gap = 132;
  const right = 540 + ((count - 1) * gap) / 2;
  // How far the line has run, in lessons: reaches 1.45 and stays there.
  const run = interpolate(frame, [from + 8, from + 60], [0, 1.45], { ...clamp, easing: Easing.out(Easing.quad) });
  const dim = interpolate(frame, [from + 72, from + 90], [1, 0.4], clamp);
  return (
    <div style={{ position: 'absolute', left: 0, right: 0, top, height: 80, opacity: leave }}>
      <div style={{ position: 'absolute', left: right - (count - 1) * gap, width: (count - 1) * gap, top: 37, height: 6, borderRadius: 3, background: 'rgba(217,190,148,0.22)' }} />
      <div style={{ position: 'absolute', left: right - run * gap, width: run * gap, top: 37, height: 6, borderRadius: 3, background: colors.brass }} />
      {Array.from({ length: count }, (_, i) => {
        const reached = run >= i - 0.02;
        const appear = interpolate(frame, [from + i * 2, from + 8 + i * 2], [0, 1], clamp);
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: right - i * gap - 28,
              top: 12,
              width: 56,
              height: 56,
              borderRadius: '50%',
              boxSizing: 'border-box',
              border: `5px solid ${reached ? colors.brass : colors.brassSoft}`,
              background: reached ? colors.brass : colors.navyDeep,
              opacity: appear * (reached ? 1 : dim),
            }}
          />
        );
      })}
    </div>
  );
};

/** The three steps of a how-to, numbered; the current one is filled. */
export const StepDots: React.FC<{ steps: number[]; from: number; out: number; top: number }> = ({ steps, from, out, top }) => {
  const frame = useCurrentFrame();
  if (frame < from || frame >= out) return null;
  const show = interpolate(frame, [from, from + 8, out - 8, out], [0, 1, 1, 0], clamp);
  const numerals = ['1', '2', '3', '4'];
  return (
    <div dir="rtl" style={{ position: 'absolute', left: 0, right: 0, top, display: 'flex', justifyContent: 'center', alignItems: 'center', gap: 22, opacity: show }}>
      {steps.map((start, i) => {
        const on = interpolate(frame, [start, start + 8], [0, 1], { ...clamp, easing: ease });
        const done = i < steps.length - 1 && frame >= steps[i + 1];
        return (
          <React.Fragment key={i}>
            {i > 0 ? <div style={{ width: 70, height: 5, borderRadius: 3, background: frame >= start ? colors.brass : 'rgba(217,190,148,0.3)' }} /> : null}
            <div
              style={{
                width: 64,
                height: 64,
                borderRadius: '50%',
                boxSizing: 'border-box',
                border: `4px solid ${on > 0 ? colors.brass : 'rgba(217,190,148,0.45)'}`,
                background: on > 0 ? (done ? 'rgba(169,130,79,0.35)' : colors.brass) : 'transparent',
                color: colors.white,
                fontFamily: fonts.body,
                fontWeight: 700,
                fontSize: 36,
                lineHeight: '56px',
                textAlign: 'center',
                transform: `scale(${1 + 0.12 * on * (done ? 0 : 1)})`,
                opacity: on > 0 ? 1 : 0.7,
              }}
            >
              {numerals[i]}
            </div>
          </React.Fragment>
        );
      })}
    </div>
  );
};
