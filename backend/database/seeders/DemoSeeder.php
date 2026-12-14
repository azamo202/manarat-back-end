<?php

namespace Database\Seeders;

use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonGroup;
use App\Models\Question;
use App\Models\Quiz;
use App\Models\User;
use Illuminate\Database\Seeder;

/**
 * Sample content for local development and demos — NOT for production.
 *
 *   admin@manarat.test   / password
 *   student@manarat.test / password
 */
class DemoSeeder extends Seeder
{
    /** Neutral public-domain placeholder video; replace with the real lessons. */
    private const VIDEO = 'aqz-KE-bpKQ';

    public function run(): void
    {
        if (app()->isProduction()) {
            $this->command?->error('DemoSeeder must not run in production.');

            return;
        }

        $admin = $this->user('admin@manarat.test', 'مدير المنصة', '0500000000', true);
        $this->user('student@manarat.test', 'طالب علم تجريبي', '0511111111', false);

        $catalogue = [
            ['كتاب التوحيد', 'الشيخ عبدالرزاق البدر', 'مبتدئ', 'شرح مفصل لكتاب التوحيد الذي هو حق الله على العبيد، مع بيان أدلة كل باب من الكتاب والسنة وآثار السلف.'],
            ['الأصول الثلاثة وأدلتها', 'الشيخ عبدالرزاق البدر', 'مبتدئ', 'دراسة الأصول الثلاثة التي يجب على كل مسلم ومسلمة معرفتها: معرفة الرب، ومعرفة الدين، ومعرفة النبي ﷺ.'],
            ['العقيدة الواسطية', 'الشيخ عبدالرزاق البدر', 'متوسط', 'متن جامع في عقيدة أهل السنة والجماعة لشيخ الإسلام ابن تيمية رحمه الله.'],
            ['الأدعية والأذكار', 'الشيخ عبدالرزاق البدر', 'عام', 'شرح مفصل للكلم الطيب والأذكار اليومية المأثورة عن النبي ﷺ، لتكون حصناً للمسلم في حياته اليومية.'],
        ];

        foreach ($catalogue as $index => [$title, $teacher, $level, $description]) {
            $course = Course::firstOrCreate(['title' => $title], [
                'teacher' => $teacher,
                'level' => $level,
                'description' => $description,
                'section' => $index < 3 ? 'homepage' : 'general',
                'is_active' => true,
            ]);

            if ($course->lessons()->exists()) {
                continue;
            }

            foreach (['الباب الأول: المقدمات', 'الباب الثاني: الشرح'] as $g => $groupTitle) {
                $group = LessonGroup::create([
                    'course_id' => $course->id,
                    'title' => $groupTitle,
                    'order_number' => $g + 1,
                ]);

                for ($i = 1; $i <= 3; $i++) {
                    Lesson::create([
                        'course_id' => $course->id,
                        'lesson_group_id' => $group->id,
                        'title' => 'الدرس '.($g * 3 + $i).': '.($g === 0 ? 'تمهيد ومدخل' : 'شرح المتن').' ('.$i.')',
                        'youtube_video_id' => self::VIDEO,
                        'duration_in_seconds' => 635,
                        'order_number' => $i,
                    ]);
                }
            }
        }

        $this->seedQuizzes($admin);
    }

    private function seedQuizzes(User $admin): void
    {
        if (Quiz::exists()) {
            return;
        }

        $course = Course::where('title', 'كتاب التوحيد')->firstOrFail();
        $firstLesson = $course->lessons()->orderBy('lesson_group_id')->orderBy('order_number')->first();

        $q = fn (string $type, string $content, int $points, array $options = [], ?string $explanation = null) => tap(
            Question::create([
                'type' => $type,
                'content' => $content,
                'points' => $points,
                'difficulty' => 'medium',
                'explanation' => $explanation,
                'created_by' => $admin->id,
            ]),
            function (Question $question) use ($options) {
                foreach ($options as $i => $option) {
                    $question->options()->create([
                        'content' => $option[0],
                        'is_correct' => $option[1] ?? true,
                        'match_target' => $option[2] ?? null,
                        'order_number' => $i,
                    ]);
                }
            }
        );

        // A short quiz gating the first lesson.
        $lessonQuestions = [
            $q('multiple_choice', 'ما هو حق الله على العبيد؟', 10, [
                ['أن يعبدوه ولا يشركوا به شيئاً', true],
                ['أن يكثروا من النوافل فقط', false],
                ['أن يحفظوا المتون', false],
                ['أن يسافروا لطلب العلم', false],
            ], 'كما في حديث معاذ رضي الله عنه: «حق الله على العباد أن يعبدوه ولا يشركوا به شيئاً».'),
            $q('true_false', 'التوحيد هو إفراد الله تعالى بالعبادة.', 10, [['صح', true], ['خطأ', false]]),
            $q('multiple_select', 'اختر أقسام التوحيد الثلاثة:', 15, [
                ['توحيد الربوبية', true],
                ['توحيد الألوهية', true],
                ['توحيد الأسماء والصفات', true],
                ['توحيد الأقوال', false],
            ]),
        ];

        $lessonQuiz = Quiz::create([
            'title' => 'اختبار الدرس الأول',
            'description' => 'اختبار قصير للتأكد من ضبط الدرس قبل الانتقال لما بعده.',
            'lesson_id' => $firstLesson?->id,
            'course_id' => $course->id,
            'passing_score' => 60,
            'max_attempts' => 0,
            'show_correct_answers' => true,
            'status' => 'published',
            'created_by' => $admin->id,
        ]);
        $this->attach($lessonQuiz, $lessonQuestions);

        // A comprehensive quiz showcasing every question type.
        $allTypes = [
            ...$lessonQuestions,
            $q('fill_in_blank', 'أكمل: أول ما يجب على المكلف معرفته هو ___ .', 10, [['التوحيد']]),
            $q('ordering', 'رتّب مراتب الدين من الأدنى إلى الأعلى:', 15, [['الإسلام'], ['الإيمان'], ['الإحسان']]),
            $q('matching', 'طابق كل أصل بما يدل عليه:', 15, [
                ['معرفة الرب', true, 'من ربك؟'],
                ['معرفة الدين', true, 'ما دينك؟'],
                ['معرفة النبي ﷺ', true, 'من نبيك؟'],
            ]),
            $q('short_text', 'كم عدد أركان الإسلام؟', 10, [['خمسة|5|خمس']]),
            $q('long_text', 'اكتب في بضعة أسطر عن أهمية دراسة التوحيد لطالب العلم.', 15),
        ];

        $finalQuiz = Quiz::create([
            'title' => 'الاختبار الشامل — كتاب التوحيد',
            'description' => 'اختبار شامل يتضمن جميع أنواع الأسئلة، ومدته محددة.',
            'course_id' => $course->id,
            'passing_score' => 60,
            'time_limit_minutes' => 20,
            'max_attempts' => 3,
            'shuffle_answers' => true,
            'show_correct_answers' => true,
            'status' => 'published',
            'created_by' => $admin->id,
        ]);
        $this->attach($finalQuiz, $allTypes);
    }

    /** @param list<Question> $questions */
    private function attach(Quiz $quiz, array $questions): void
    {
        foreach ($questions as $i => $question) {
            $quiz->questions()->attach($question->id, ['order_number' => $i + 1]);
        }
    }

    /**
     * Demo accounts always end up with the documented password, even when
     * the account already existed (e.g. the admin created by DatabaseSeeder
     * with a random password). Safe: this seeder refuses to run in production.
     */
    private function user(string $email, string $name, string $phone, bool $admin): User
    {
        $user = User::firstOrNew(['email' => $email]);

        if (! $user->exists) {
            $user->fill([
                'full_name' => $name,
                'phone_number' => $phone,
                'city' => 'المدينة المنورة',
            ]);
        }

        $user->password = 'password';
        $user->is_admin = $admin;
        $user->save();

        return $user;
    }
}
