#!/usr/bin/env python3
"""Free, offline voiceover for a reel (no API key, no account).

Voice: Piper «ar_JO-kareem-medium», run through sherpa-onnx.
This is a synthetic voice. It is a stand-in until a human or a studio-grade
voice is recorded; see README.md → «التعليق الصوتي».

    pip install "sherpa-onnx<2" soundfile numpy
    # voice  : https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-ar_JO-kareem-medium.tar.bz2
    # checker: https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-turbo.tar.bz2
    PIPER_VOICE_DIR=…/vits-piper-ar_JO-kareem-medium \
    WHISPER_DIR=…/sherpa-onnx-whisper-turbo \
    python3 voiceover/make-free-voiceover.py 02-locked-lesson

For every sentence it records several takes, transcribes each one back with
Whisper, keeps the take whose transcript is closest to the script, and lays
the sentences on the video's timeline. It writes

    voiceover/<name>.wav    the narration track (render.mjs picks it up)
    voiceover/<name>.json   where every sentence and pause falls, for the captions
    voiceover/takes/        the chosen take of each sentence; a sentence whose
                            text is unchanged is reused, so editing one line
                            does not move the others (delete a file to redo it)

The spelling passed to the voice is tuned for this voice only (which vowels
are written out changes how it pronounces a word); the text on screen comes
from the video file, not from here.
"""
import glob
import hashlib
import json
import os
import re
import sys

import numpy as np
import sherpa_onnx
import soundfile as sf

FPS = 30
HERE = os.path.dirname(os.path.abspath(__file__))

# name → (total frames, [(start frame, expected transcript, text for the voice)])
REELS = {
    '02-locked-lesson': (705, [
        (5, 'هذا الدرس مقفل ولن يفتح الا بشرط واحد ان تتقن الدرس الذي قبله',
         'هَذَا الدَّرْسُ مُقْفَلْ، وَلَنْ يُفْتَحَ إِلَّا بِشَرْطٍ وَاحِدْ: أَنْ تُتْقِنَ الدَّرْسَ الَّذِي قَبْلَهْ.'),
        (206, 'شاهد الدرسة ثم انجح في اختباره القصير',
         'شَاهِدِ الدَّرْسَ، ثُمَّ انْجَحْ فِي اخْتِبَارِهِ القصير.'),
        (323, 'نجحت يفتح لك الدرس التالي',
         'نجَحتَ؟ يُفْتَحُ لَكَ الدَّرْسُ التَّالِي.'),
        (415, 'هكذا تبني علمك درجة درجة بلا قفز ولا ثغرات',
         'هَكَذَا تَبْنِي عِلْمَكَ دَرَجَةً دَرَجَةْ، بِلَا قَفْزٍ وَلَا ثَغَرَاتْ.'),
        (586, 'حمل التطبيق منارة التوحيد والسنة',
         'حَمِّلِ التطبيق: مَنارةَ التوحيد والسنة.'),
    ]),
}

TAKES = 6
LENGTH_SCALE = 0.9  # < 1 is faster


def voice():
    d = os.environ['PIPER_VOICE_DIR']
    model = glob.glob(os.path.join(d, '*.onnx'))[0]
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
        vits=sherpa_onnx.OfflineTtsVitsModelConfig(
            model=model, tokens=os.path.join(d, 'tokens.txt'), data_dir=os.path.join(d, 'espeak-ng-data'),
            length_scale=LENGTH_SCALE, noise_scale=0.5, noise_scale_w=0.7),
        num_threads=4, provider='cpu')))


def checker():
    d = os.environ.get('WHISPER_DIR')
    if not d:
        return None
    one = lambda pattern: glob.glob(os.path.join(d, pattern))[0]
    rec = sherpa_onnx.OfflineRecognizer.from_whisper(
        encoder=one('*encoder.int8.onnx'), decoder=one('*decoder.int8.onnx'), tokens=one('*tokens.txt'),
        language='ar', task='transcribe', num_threads=4)

    def transcribe(samples, rate):
        stream = rec.create_stream()
        stream.accept_waveform(rate, samples)
        rec.decode_stream(stream)
        return stream.result.text.strip()
    return transcribe


def normalise(text):
    text = re.sub('[\u064b-\u0652\u0670]', '', text)
    text = re.sub('[أإآ]', 'ا', text)
    text = re.sub('[^\u0621-\u064a ]', '', text)
    return ' '.join(text.split())


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        prev, row[0] = row[:], i
        for j, y in enumerate(b, 1):
            row[j] = min(prev[j] + 1, row[j - 1] + 1, prev[j - 1] + (x != y))
    return row[-1]


def trim(samples, rate, pad=0.03):
    loud = np.where(np.abs(samples) > 0.01 * np.abs(samples).max())[0]
    return samples[max(0, loud[0] - int(pad * rate)):min(len(samples), loud[-1] + int(pad * rate))]


def pauses(samples, rate, shortest=0.08):
    hop = int(rate * 0.01)
    env = np.array([np.abs(samples[i:i + hop]).max() for i in range(0, len(samples), hop)])
    quiet = env < 0.04 * env.max()
    found, i = [], 0
    while i < len(quiet):
        j = i
        while j < len(quiet) and quiet[j]:
            j += 1
        if j - i >= shortest * 100:
            found.append([round(i * 0.01, 2), round(j * 0.01, 2)])
        i = max(j, i + 1)
    return found


def main(name):
    frames, sentences = REELS[name]
    tts, transcribe = voice(), checker()
    track, rate, report = None, None, []
    for start, expected, text in sentences:
        key = hashlib.sha1(f'{text}|{LENGTH_SCALE}'.encode()).hexdigest()[:10]
        kept = os.path.join(HERE, 'takes', f'{name}-{key}.wav')
        if os.path.exists(kept):
            samples, rate = sf.read(kept, dtype='float32')
            heard = transcribe(samples, rate) if transcribe else ''
            miss = distance(normalise(heard), expected) if transcribe else 0
        else:
            best = None
            for _ in range(TAKES if transcribe else 1):
                audio = tts.generate(text, sid=0, speed=1.0)
                rate = audio.sample_rate
                samples = trim(np.array(audio.samples, dtype=np.float32), rate)
                heard = transcribe(samples, rate) if transcribe else ''
                miss = distance(normalise(heard), expected) if transcribe else 0
                if best is None or miss < best[0]:
                    best = (miss, samples, heard)
                if miss == 0:
                    break
            miss, samples, heard = best
            os.makedirs(os.path.dirname(kept), exist_ok=True)
            sf.write(kept, samples, rate, subtype='PCM_16')
        if track is None:
            track = np.zeros(int(frames / FPS * rate), dtype=np.float32)
        edge = int(0.005 * rate)
        samples[:edge] *= np.linspace(0, 1, edge)
        samples[-edge:] *= np.linspace(1, 0, edge)
        at = int(start / FPS * rate)
        if at + len(samples) > len(track):
            sys.exit(f'sentence at frame {start} runs past the end of the video')
        track[at:at + len(samples)] += samples
        report.append({
            'startFrame': start,
            'endFrame': start + round(len(samples) / rate * FPS),
            'seconds': round(len(samples) / rate, 2),
            'pausesInSeconds': pauses(samples, rate),
            'pauseFrames': [[start + round(a * FPS), start + round(b * FPS)] for a, b in pauses(samples, rate)],
            'heardByWhisper': heard,
            'lettersOff': miss,
        })
        print(report[-1])
    sf.write(os.path.join(HERE, f'{name}.wav'), track, rate, subtype='PCM_16')
    with open(os.path.join(HERE, f'{name}.json'), 'w', encoding='utf-8') as f:
        json.dump({'voice': 'Piper ar_JO-kareem-medium (synthetic)', 'fps': FPS, 'frames': frames, 'sentences': report},
                  f, ensure_ascii=False, indent=2)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '02-locked-lesson')
