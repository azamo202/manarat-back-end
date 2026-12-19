import React from 'react';
import { Composition } from 'remotion';
import { FPS, HEIGHT, WIDTH } from './brand';
import { V2Cover } from './videos/V2Cover';
import { V2LockedLesson, V2_FRAMES } from './videos/V2LockedLesson';

export const Root: React.FC = () => (
  <>
    <Composition id="V2LockedLesson" component={V2LockedLesson} durationInFrames={V2_FRAMES} fps={FPS} width={WIDTH} height={HEIGHT} />
    {/* A one-frame composition (not <Still>) so recorded clips are addressed at 30 fps. */}
    <Composition id="V2Cover" component={V2Cover} durationInFrames={1} fps={FPS} width={WIDTH} height={HEIGHT} />
  </>
);
