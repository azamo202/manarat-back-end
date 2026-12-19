<div dir="rtl">

# فيديوهات التسويق — منارة التوحيد والسنة

مشروع مستقل لا يغيّر شيئًا في `app/` ولا `backend/`. يسجّل شاشات التطبيق الحقيقية
ببيانات التطبيق التجريبية، ثم يركّب منها فيديوهات عمودية 1080×1920 بـ Remotion.

| المجلد | المحتوى |
|---|---|
| `scripts/scripts-ar.md` | الأفكار الخمس، نصوص التعليق مشكّلة، وجداول المشاهد |
| `capture/` | تسجيل التطبيق وهو يعمل، إطارًا بإطار (Playwright) |
| `public/captures/` | المقاطع المسجّلة وملف توقيت الضغطات لكل مقطع |
| `src/` | مشروع Remotion: الهوية، الهاتف، الترجمة، المشهد الختامي، وكل فيديو في ملف |
| `out/` | ما يُسلَّم: MP4، صورة الغلاف، ووصف النشر |

## التعديل والتصدير

```bash
npm install
npm run studio                                  # معاينة وتعديل مباشر
node render.mjs V2LockedLesson --out 02-locked-lesson   # تصدير MP4 (H.264 + AAC)
node render.mjs V2LockedLesson --stills 30,140,300      # لقطات للفحص
```

التوقيتات والترجمة وحركة الكاميرا لكل فيديو في ملفه، مثل `src/videos/V2LockedLesson.tsx`.
الألوان والخطوط في `src/brand.ts`، وهي ألوان التطبيق وخطوطه نفسها.

إن مُنع Remotion من تنزيل متصفحه، حدّد متصفحًا موجودًا:
`BROWSER=/path/to/chrome-headless-shell node render.mjs …`

## التعليق الصوتي

الصوت الوحيد في الفيديو هو المعلّق. ضع التسجيل في `voiceover/<اسم الملف>.wav`
(مثل `voiceover/02-locked-lesson.wav`) ثم أعد التصدير: يُضبط مستواه على ‎-14 LUFS ويُدمج.
بدون ملف صوت يخرج الفيديو بمسار صوتي صامت.

لتوليد الصوت آليًا على جهازك: انسخ `.env.example` إلى `.env` وضع فيه مفتاح مزوّد واحد.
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
