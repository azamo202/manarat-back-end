import { continueRender, delayRender, staticFile } from 'remotion';

/** Palette of the app itself — app/lib/core/theme/app_theme.dart (AppColors). */
export const colors = {
  navy: '#1F3550',
  navyDeep: '#14243A',
  brass: '#A9824F',
  brassSoft: '#D9BE94',
  sage: '#56635A',
  parchment: '#F7F4ED',
  ink: '#10141A',
  success: '#2F7D5B',
  white: '#FFFFFF',
};

/** The app's two families: IBM Plex Sans Arabic (text) and Amiri (display). */
export const fonts = {
  body: 'IBMPlexSansArabic',
  display: 'Amiri',
};

export const FPS = 30;
export const WIDTH = 1080;
export const HEIGHT = 1920;

/**
 * Areas the Instagram / TikTok interface covers. Nothing that must be read
 * goes outside this box.
 */
export const safe = { top: 250, bottom: 1500, left: 70, right: 1010 };

const faces: [string, string, string][] = [
  ['IBMPlexSansArabic', 'IBMPlexSansArabic-Regular.ttf', '400'],
  ['IBMPlexSansArabic', 'IBMPlexSansArabic-Medium.ttf', '500'],
  ['IBMPlexSansArabic', 'IBMPlexSansArabic-SemiBold.ttf', '600'],
  ['IBMPlexSansArabic', 'IBMPlexSansArabic-Bold.ttf', '700'],
  ['Amiri', 'Amiri-Regular.ttf', '400'],
  ['Amiri', 'Amiri-Bold.ttf', '700'],
];

let loading: Promise<void> | null = null;

/** Loads the brand fonts once and holds rendering until they are ready. */
export const loadBrandFonts = () => {
  if (loading || typeof document === 'undefined') return;
  const handle = delayRender('brand fonts');
  loading = Promise.all(
    faces.map(async ([family, file, weight]) => {
      const face = new FontFace(family, `url(${staticFile('fonts/' + file)})`, { weight });
      document.fonts.add(await face.load());
    }),
  ).then(() => continueRender(handle));
};
