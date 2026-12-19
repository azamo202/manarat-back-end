<div dir="rtl">

# فيديوهات التسويق — منارة التوحيد والسنة

مشروع مستقل لا يغيّر شيئًا في `app/` ولا `backend/`. يسجّل شاشات التطبيق الحقيقية
ببيانات التطبيق التجريبية، ثم يركّب منها فيديوهات عمودية 1080×1920 بـ Remotion.

| المجلد | المحتوى |
|---|---|
| `scripts/scripts-ar.md` | الأفكار الخمس، نصوص التعليق مشكّلة، وجداول المشاهد |
| `capture/` | تسجيل التطبيق وهو يعمل، إطارًا بإطار (Playwright) |
| `public/captures/` | المقاطع المسجّلة وملف توقيت الضغطات لكل مقطع |
| `voiceover/` | التعليق الصوتي لكل فيديو (`.wav`) وتوقيته (`.json`)، وأداة توليده |
| `src/` | مشروع Remotion: الهوية، الهاتف، الترجمة، المشهد الختامي، وكل فيديو في ملف |
| `out/` | ما يُسلَّم: MP4، صورة الغلاف، ووصف النشر |

## الفيديوهات

| الملف في `out/` | الفكرة | التركيب (`src/videos/`) | الغلاف |
|---|---|---|---|
| `01-resume.mp4` | مشكلة ← حل: «تابع من حيث توقفت» | `V1Resume` | `V1Cover` |
| `02-locked-lesson.mp4` | أقوى ميزة: الدرس لا يُفتح حتى تُتقن ما قبله | `V2LockedLesson` | `V2Cover` |
| `03-notes.mp4` | الطريقة القديمة × التطبيق: دفتر لكل درس | `V3Notes` | `V3Cover` |
| `04-quiz.mp4` | شرح سريع: الاختبار في ثلاث خطوات | `V4Quiz` | `V4Cover` |
| `05-why.mp4` | لماذا هذا التطبيق + دعوة التحميل | `V5Why` | `V5Cover` |

لكل فيديو: `<الاسم>.mp4` و`<الاسم>-cover.png` و`<الاسم>-caption.txt` (وصف النشر، وفيه موضع رابط التحميل).

## التعديل والتصدير

```bash
npm install
npm run studio                                  # معاينة وتعديل مباشر
node render.mjs V1Resume --out 01-resume        # تصدير MP4 (H.264 + AAC) مع voiceover/01-resume.wav
node render.mjs V1Resume --stills 30,140,300    # لقطات للفحص
node render.mjs V1Cover --stills 0 --dir out    # صورة الغلاف
```

اسم `--out` هو اسم ملف التعليق في `voiceover/`، فبه يُدمج الصوت.

المقاطع وحركة الكاميرا والإطارات النحاسية لكل فيديو في ملفه، مثل `src/videos/V1Resume.tsx`.
في الفيديوهات ١ و٣ و٤ و٥ تُقرأ أوقات الترجمة والمشاهد من `voiceover/<الاسم>.json`
(`t(i)` = بداية الجملة القصيرة رقم i)، فإذا تغيّر التعليق تبعته المشاهد. الفيديو ٢ أوقاته مكتوبة في ملفه.
المكوّنات المشتركة في `src/components/`: `Reel` (المسرح: الخلفية، الهاتف، الترجمة، الختام)،
`Phone` (المقطع المسجّل والكاميرا والضغطات)، `Opening` (سؤال البداية والرسوم المجردة)، `Cover`.
الألوان والخطوط في `src/brand.ts`، وهي ألوان التطبيق وخطوطه نفسها.

مشغّل الفيديو في صفحة الدرس يظهر فارغًا في التسجيل (لا اتصال بيوتيوب في بيئة التسجيل)، لذلك
تُقصّ الصورة تحته مباشرة (`bands` في `Reel`) أو تُنزَّل الكاميرا عنه؛ لا يُغطّى بشيء مرسوم.

إن مُنع Remotion من تنزيل متصفحه، حدّد متصفحًا موجودًا:
`BROWSER=/path/to/chrome-headless-shell node render.mjs …`

## التعليق الصوتي

الصوت الوحيد في الفيديو هو المعلّق. ضع التسجيل في `voiceover/<اسم الملف>.wav`
(مثل `voiceover/02-locked-lesson.wav`) ثم أعد التصدير: يُضبط مستواه على ‎-14 LUFS ويُدمج.
بدون ملف صوت يخرج الفيديو بمسار صوتي صامت.

**الصوت الحالي آلي ومجاني** (Piper «ar_JO-kareem-medium»، يعمل على الجهاز بلا مفتاح ولا حساب)،
وهو بديل مؤقت إلى أن يُسجَّل صوت بشري أو صوت آلي أعلى جودة:

```bash
pip install "sherpa-onnx<2" soundfile numpy
# نزّل الصوت وبرنامج التفريغ (الروابط في أول الملف) ثم:
PIPER_VOICE_DIR=…/vits-piper-ar_JO-kareem-medium WHISPER_DIR=…/sherpa-onnx-whisper-turbo \
  python3 voiceover/make-free-voiceover.py 01-resume 03-notes 04-quiz 05-why
```

- نصوص التعليق في أول الملف (`REELS`): `say` ما يُنطق (مشكولًا كما يحسن الصوت نطقه)، و`show` ما يُعرض ترجمةً.
- يسجّل عدة محاولات لكل جملة، ويفرّغها آليًا، ويُبقي الأقرب إلى النص، ثم يصفّ الجمل ويكتب التوقيت.
- `voiceover/<الاسم>.json` فيه بداية كل جملة ووقفة، وأوقات الترجمة، وإطار المشهد الختامي؛ منه تأخذ الفيديوهات توقيتها.
- لا تُعِد توليد `02-locked-lesson` إلا إن أردت تغيير صوته: مشاهده موقّتة يدويًا على تسجيله الحالي.
- `voiceover/takes/` فيه التسجيل المختار لكل جملة؛ الجملة التي لم يتغير نصها يُعاد استعمالها كما هي.
- `voiceover/samples/` عينات الجملة نفسها بثلاثة أصوات.
- **الترخيص:** بطاقة صوت «kareem» تحيل إلى مصدر بيانات التدريب دون نص ترخيص صريح، فحقّ استعماله
  في إعلان تجاري غير مؤكَّد. الصوتان الآخران («miro» و«dii») مصدرهما واحد، وترخيص «dii» المكتوب
  (CC BY-NC-SA) يمنع الاستعمال التجاري. للنشر الإعلاني يُفضَّل صوت بشري أو مزوّد بترخيص تجاري واضح.

لتسجيل بشري: سجّل الجمل كما في `scripts/scripts-ar.md`، وضع الملف باسم الفيديو، ثم عدّل
`from` و`to` في `voiceover/<الاسم>.json` (و`frames` و`endCardFrame`) لتوافق التسجيل؛ وللفيديو ٢
عدّل `captions` في `src/videos/V2LockedLesson.tsx`.

لصوت آلي من مزوّد مدفوع أو بمفتاح: انسخ `.env.example` إلى `.env` وضع فيه مفتاح مزوّد واحد.
الملف `.env` مستثنى من git، فلا يُرفع ولا يُكتب المفتاح في أي محادثة.

## إعادة تسجيل الشاشات

التسجيل يحتاج نسخة عاملة من التطبيق ببياناته التجريبية (`DemoSeeder`)، في نسخة جانبية
من `backend/` حتى لا يُمسّ الأصل:

```bash
cp -a ../backend /tmp/manarat-backend && cp -a ../app /tmp/manarat-app
(cd /tmp/manarat-backend && composer install && cp .env.example .env && php artisan key:generate \
   && touch database/database.sqlite && php artisan migrate --force)
(cd /tmp/manarat-app && flutter pub get && flutter build web --release --no-web-resources-cdn \
   && cp -R build/web/. /tmp/manarat-backend/public/)
(cd /tmp/manarat-backend && php artisan serve --port=8000) &

BACKEND=/tmp/manarat-backend capture/reset-demo.sh lesson1-watched
FRAMES=/tmp/manarat-frames node capture/v2-locked-lesson.js
# الفيديوهات الأخرى، بهذا الترتيب (كل تسجيل يبني على حالة ما قبله):
BACKEND=/tmp/manarat-backend capture/reset-demo.sh lesson1-watched
FRAMES=/tmp/manarat-frames node capture/v3-notes.js      # v3-notes, v3-return
BACKEND=/tmp/manarat-backend capture/reset-demo.sh lesson1-watched
FRAMES=/tmp/manarat-frames node capture/v4-quiz.js       # v4-quiz
FRAMES=/tmp/manarat-frames node capture/v1-resume.js     # v1-course, v1-home (بعد اجتياز الاختبار)
FRAMES=/tmp/manarat-frames node capture/v5-why.js        # v5-catalog, v5-guest-home
ffmpeg -framerate 30 -i /tmp/manarat-frames/v2-flow/%05d.png \
  -vf "scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p" \
  -c:v libx264 -crf 15 -g 15 public/captures/v2-flow.mp4
```

التسجيل من نسخة الويب للتطبيق نفسه (نفس كود Flutter) بمقاس هاتف 360×780 وبدقة 1080×2340.
ساعة الصفحة تُقدَّم إطارًا واحدًا في كل مرة، فتظهر حركة التطبيق كما هي دون إسقاط إطارات.

## ترخيص الأدوات

- الخطوط (IBM Plex Sans Arabic و Amiri) منسوخة من التطبيق، برخصة OFL المرفقة.
- Remotion مجاني للأفراد والجهات الصغيرة، والشركات الأكبر تحتاج رخصة: https://remotion.pro/license

</div>
