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
    voiceover/<name>.json   the timeline: video length, where the end card
                            starts, every sentence and pause, and the caption
                            chunks with their frames (the video files read it)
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

# A reel is a list of sentences. Each sentence:
#   say     the spelling passed to the voice (tuned for this voice only: which
#           vowels are written out changes how it pronounces a word)
#   show    the same words as they appear on screen, cut into caption chunks
#   start   (optional) the video frame it starts at; otherwise it follows the
#           previous sentence after `gap` frames
#   end_card  True for the closing line, spoken over the end card
REELS = {
    '01-resume': [
        dict(say='كَمْ سِلْسِلَةَ دُرُوسٍ بَدَأْتَهَا، وَلَمْ تُكْمِلْهَا؟', show=['كم سلسلةَ دروسٍ بدأتَها', 'ولم تُكملها؟']),
        dict(say='مَقْطَعٌ هُنَا، وَمَقْطَعٌ هُنَاكَ، ثُمَّ تَنْسَى أَيْنَ تَوَقَّفْتَ.', show=['مقطعٌ هنا', 'ومقطعٌ هناك', 'ثم تنسى أين توقفت']),
        dict(say='فِي مَنارةِ التوحيد والسنة، الدُّرُوسُ مُرَتَّبَةٌ، دَرْسًا بَعْدَ دَرْسْ.', show=['في منارة التوحيد والسنة', 'الدروس مرتّبة', 'درسًا بعد درس']),
        dict(say='وَتَقَدُّمُكَ يُحْفَظُ تِلْقَائِيًّا.', show=['وتقدّمك يُحفظ تلقائيًا'], hear='وتقدومك يحفظ تلقائيا'),
        dict(say='تَفْتَحُ التَّطْبِيقَ، فَتُكْمِلُ مِنْ حَيْثُ تَوَقَّفْتَ.', show=['تفتح التطبيق', 'فتُكمل من حيث توقفت']),
        dict(say='حَمِّلِ التطبيق، وَابْدَأْ دَرْسَكَ الْأَوَّلْ.', show=[], end_card=True),
    ],
    '02-locked-lesson': [
        dict(start=5, say='هَذَا الدَّرْسُ مُقْفَلْ، وَلَنْ يُفْتَحَ إِلَّا بِشَرْطٍ وَاحِدْ: أَنْ تُتْقِنَ الدَّرْسَ الَّذِي قَبْلَهْ.', show=[]),
        dict(start=206, say='شَاهِدِ الدَّرْسَ، ثُمَّ انْجَحْ فِي اخْتِبَارِهِ القصير.', show=[], hear='شاهد الدرسة ثم انجح في اختباره القصير'),
        dict(start=323, say='نجَحتَ؟ يُفْتَحُ لَكَ الدَّرْسُ التَّالِي.', show=[]),
        dict(start=415, say='هَكَذَا تَبْنِي عِلْمَكَ دَرَجَةً دَرَجَةْ، بِلَا قَفْزٍ وَلَا ثَغَرَاتْ.', show=[]),
        dict(start=586, say='حَمِّلِ التطبيق: مَنارةَ التوحيد والسنة.', show=[], end_card=True),
    ],
    '03-notes': [
        dict(say='أَيْنَ فَوَائِدُ دَرْسِ الْأُسْبُوعِ الْمَاضِي؟', show=['أين فوائد درس الأسبوع الماضي؟']),
        dict(say='قَدِيمًا: وَرَقَةٌ هُنَا، وَمُلَاحَظَةٌ هُنَاكَ، ثُمَّ تَضِيعْ.', show=['قديمًا: ورقةٌ هنا', 'وملاحظةٌ هناك', 'ثم تضيع']),
        dict(say='وَالْيَوْمْ: لِكُلِّ دَرْسٍ دَفْتَرُهُ الْخَاصُّ بِكْ.', show=['واليوم', 'لكل درس دفتره الخاص بك']),
        dict(say='تَكْتُبُ الْفَائِدَةَ وَأَنْتَ تُشَاهِدْ، فَتُحْفَظُ تِلْقَائِيًّا.', show=['تكتب الفائدة وأنت تشاهد', 'فتُحفظ تلقائيًا'], hear='تكتب الفائدة وانت تشاهد فتحفظ تلقائيا'),
        dict(say='وَتَعُودُ إِلَيْهَا مَتَى شِئْتْ، فِي مَكَانِهَا.', show=['وتعود إليها متى شئت', 'في مكانها']),
        dict(say='حَمِّلِ التطبيق: مَنارةَ التوحيد والسنة.', show=[], end_card=True),
    ],
    '04-quiz': [
        dict(say='شَاهَدْتَ الدَّرْسْ، لَكِنْ هَلْ فَهِمْتَهُ فِعْلًا؟', show=['شاهدتَ الدرس', 'لكن هل فهمتَه فعلًا؟']),
        dict(say='اِعْرِفْ ذَلِكَ بِاخْتِبَارٍ قَصِيرْ.', show=['اعرف ذلك باختبار قصير']),
        dict(say='أَوَّلًا: افْتَحِ اخْتِبَارَ الدَّرْسْ، وَاضْغَطْ: ابْدَأِ الِاخْتِبَارْ.', show=['أولًا: افتح اختبار الدرس', 'واضغط «ابدأ الاختبار»'], hear='اولا افتح اختبار الدرس واضغط ابدا الاختبار'),
        dict(say='ثَانِيًا: أَجِبْ عَلَى مَهْلِكَ، فَإِجَابَاتُكَ مَحْفُوظَةٌ تِلْقَائِيًّا.', show=['ثانيًا: أجب على مهلك', 'فإجاباتك محفوظة تلقائيًا']),
        dict(say='ثَالِثًا: سَلِّمْ، لِتَظْهَرَ نَتِيجَتُكَ مَعَ شَرْحِ الْإِجَابَاتْ.', show=['ثالثًا: سلِّم', 'لتظهر نتيجتك', 'مع شرح الإجابات']),
        dict(say='حَمِّلِ التطبيق: واختَبِر فَهمَك.', show=[], end_card=True),
    ],
    '05-why': [
        dict(say='مِنْ أَيْنَ تَبْدَأُ طَلَبَ الْعِلْمْ؟', show=['من أين تبدأ طلب العلم؟']),
        dict(say='مِنْ مَنْهَجٍ مُرَتَّبْ، يَأْخُذُكَ دَرْسًا بَعْدَ دَرْسْ.', show=['من منهج مرتّب', 'يأخذك درسًا بعد درس']),
        dict(say='دُرُوسٌ مَرْئِيَّةٌ فِي الْعَقِيدَةِ والسنة.', show=['دروس مرئية في العقيدة والسنة'], hear='دروس مرئيت في العقيدة والسنة'),
        dict(say='وَدَفْتَرٌ لِفَوَائِدِكَ، وَاخْتِبَارٌ يُثَبِّتُ مَا تَعَلَّمْتَ.', show=['ودفتر لفوائدك', 'واختبار يثبّت ما تعلمت']),
        dict(say='كُلُّ ذَلِكَ فِي تَطْبِيقٍ وَاحِدْ، وَمَجَّانًا.', show=['كل ذلك في تطبيق واحد', 'ومجانًا']),
        dict(say='حَمِّلِ التطبيق: مَنارةَ التوحيد والسنة.', show=[], end_card=True),
    ],
}

LEAD = 5       # frames of silence before the first word
GAP = 8        # frames between sentences
TAIL = 22      # frames after the last word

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


def pauses(samples, rate, shortest=0.07):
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


def letters(text):
    return len(re.sub('[^\u0621-\u064a]', '', normalise(text)))


def take(name, sentence, tts, transcribe):
    """The kept take of a sentence, or the best of several new ones."""
    text = sentence['say']
    expected = sentence.get('hear') or normalise(text)
    key = hashlib.sha1(f'{text}|{LENGTH_SCALE}'.encode()).hexdigest()[:10]
    kept = glob.glob(os.path.join(HERE, 'takes', f'*-{key}.wav'))
    if kept:
        samples, rate = sf.read(kept[0], dtype='float32')
        heard = transcribe(samples, rate) if transcribe else ''
        return samples, rate, heard, distance(normalise(heard), expected) if transcribe else 0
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
    os.makedirs(os.path.join(HERE, 'takes'), exist_ok=True)
    sf.write(os.path.join(HERE, 'takes', f'{name}-{key}.wav'), samples, rate, subtype='PCM_16')
    return samples, rate, heard, miss


def chunk_starts(show, seconds, quiet):
    """Where each caption chunk starts inside a sentence, in seconds: the share
    of letters before it, moved to the pause nearest to that point."""
    total = sum(letters(c) for c in show) or 1
    starts, before = [0.0], 0
    for chunk in show[:-1]:
        before += letters(chunk)
        guess = seconds * before / total
        near = [(abs((a + b) / 2 - guess) - 2 * (b - a), b) for a, b in quiet if abs((a + b) / 2 - guess) < 0.5 and b < seconds - 0.2]
        starts.append(min(near)[1] if near else guess)
    return starts


def main(name):
    sentences = REELS[name]
    tts, transcribe = voice(), checker()
    placed, cursor, end = [], LEAD, None
    for sentence in sentences:
        samples, rate, heard, miss = take(name, sentence, tts, transcribe)
        length = round(len(samples) / rate * FPS)
        if sentence.get('start') is not None:
            start = sentence['start']
        elif sentence.get('end_card'):
            end = cursor - GAP + 8          # the end card arrives just after the last scene's words
            start = end + 10
        else:
            start = cursor
        if sentence.get('end_card') and end is None:
            end = start - 10
        cursor = start + length + sentence.get('gap', GAP)
        placed.append((sentence, start, samples, rate, heard, miss))
    frames = cursor - GAP + TAIL
    track = np.zeros(int(frames / FPS * rate), dtype=np.float32)
    report, chunks = [], []
    for sentence, start, samples, rate, heard, miss in placed:
        samples = samples.copy()
        edge = int(0.005 * rate)
        samples[:edge] *= np.linspace(0, 1, edge)
        samples[-edge:] *= np.linspace(1, 0, edge)
        at = int(start / FPS * rate)
        track[at:at + len(samples)] += samples
        seconds = len(samples) / rate
        quiet = pauses(samples, rate)
        finish = start + round(seconds * FPS)
        starts = [start + round(t * FPS) for t in chunk_starts(sentence['show'], seconds, quiet)] if sentence['show'] else []
        for i, text in enumerate(sentence['show']):
            chunks.append({'from': max(0, starts[i] - 2), 'to': starts[i + 1] - 3 if i + 1 < len(starts) else finish + 4, 'text': text})
        report.append({
            'startFrame': start, 'endFrame': finish, 'seconds': round(seconds, 2),
            'pauseFrames': [[start + round(a * FPS), start + round(b * FPS)] for a, b in quiet],
            'heardByWhisper': heard, 'lettersOff': miss,
        })
        print(start, finish, miss, heard)
    sf.write(os.path.join(HERE, f'{name}.wav'), track, rate, subtype='PCM_16')
    with open(os.path.join(HERE, f'{name}.json'), 'w', encoding='utf-8') as f:
        json.dump({'voice': 'Piper ar_JO-kareem-medium (synthetic)', 'fps': FPS, 'frames': frames, 'endCardFrame': end,
                   'sentences': report, 'captions': chunks}, f, ensure_ascii=False, indent=2)
    print(name, 'frames', frames, 'seconds', round(frames / FPS, 2), 'end card at', end)
    for c in chunks:
        print('  ', c['from'], c['to'], c['text'])


if __name__ == '__main__':
    for reel in sys.argv[1:] or ['02-locked-lesson']:
        main(reel)
