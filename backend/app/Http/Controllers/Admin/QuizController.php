<?php

namespace App\Http\Controllers\Admin;

use App\Application\Quiz\Services\QuizAnalyticsService;
use App\Domain\Quiz\Enums\QuizStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\QuizRequest;
use App\Http\Resources\Present;
use App\Models\Question;
use App\Models\Quiz;
use App\Support\ApiPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class QuizController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search', ''));

        $quizzes = Quiz::with(['lesson:id,title,course_id', 'course:id,title'])
            ->withCount(['questions', 'attempts'])
            ->when($request->filled('status'), fn ($q) => $q->where('status', $request->query('status')))
            ->when($request->filled('course_id'), fn ($q) => $q->where('course_id', $request->integer('course_id')))
            ->when($request->filled('lesson_id'), fn ($q) => $q->where('lesson_id', $request->integer('lesson_id')))
            ->when($search !== '', fn ($q) => $q->where('title', 'like', "%{$search}%"))
            ->latest('id')
            ->paginate(min(100, max(1, $request->integer('per_page', 20))));

        return response()->json(ApiPaginator::envelope($quizzes, fn (Quiz $quiz) => Present::quiz($quiz)));
    }

    public function store(QuizRequest $request): JsonResponse
    {
        $quiz = Quiz::create($request->quizAttributes() + [
            'status' => QuizStatus::Draft->value,
            'created_by' => $request->user()->id,
        ]);

        return response()->json([
            'message' => 'تم إنشاء الاختبار كمسودة. أضف الأسئلة ثم انشره.',
            'quiz' => $this->detail($quiz),
        ], 201);
    }

    public function show(int $id): JsonResponse
    {
        return response()->json($this->detail(Quiz::findOrFail($id)));
    }

    public function update(QuizRequest $request, int $id): JsonResponse
    {
        $quiz = Quiz::findOrFail($id);
        $quiz->update($request->quizAttributes());

        return response()->json([
            'message' => 'تم تحديث الاختبار.',
            'quiz' => $this->detail($quiz),
        ]);
    }

    public function destroy(int $id): JsonResponse
    {
        Quiz::findOrFail($id)->delete();

        return response()->json(['message' => 'تم حذف الاختبار.']);
    }

    /** POST /admin/quizzes/{id}/status  { status: draft|published|archived } */
    public function setStatus(Request $request, int $id): JsonResponse
    {
        $validated = $request->validate(['status' => ['required', Rule::enum(QuizStatus::class)]]);

        $quiz = Quiz::findOrFail($id);
        $target = QuizStatus::from($validated['status']);

        if ($quiz->status !== $target) {
            if (! $quiz->status->canTransitionTo($target)) {
                throw ValidationException::withMessages([
                    'status' => ['لا يمكن تغيير حالة الاختبار بهذه الطريقة.'],
                ]);
            }

            if ($target === QuizStatus::Published && $quiz->questions()->count() === 0) {
                throw ValidationException::withMessages([
                    'status' => ['أضف سؤالاً واحداً على الأقل قبل نشر الاختبار.'],
                ]);
            }

            $quiz->update(['status' => $target->value]);
        }

        return response()->json([
            'message' => match ($target) {
                QuizStatus::Published => 'تم نشر الاختبار وأصبح متاحاً للطلاب.',
                QuizStatus::Archived => 'تمت أرشفة الاختبار.',
                QuizStatus::Draft => 'أُعيد الاختبار إلى المسودات.',
            },
            'quiz' => $this->detail($quiz),
        ]);
    }

    public function duplicate(Request $request, int $id): JsonResponse
    {
        $quiz = Quiz::with('questions')->findOrFail($id);

        $copy = DB::transaction(function () use ($quiz, $request) {
            $copy = $quiz->replicate();
            $copy->title = $quiz->title.' (نسخة)';
            $copy->status = QuizStatus::Draft->value;
            $copy->created_by = $request->user()->id;
            $copy->save();

            foreach ($quiz->questions as $question) {
                $copy->questions()->attach($question->id, [
                    'order_number' => $question->pivot->order_number,
                    'points_override' => $question->pivot->points_override,
                ]);
            }

            return $copy;
        });

        return response()->json([
            'message' => 'تم إنشاء نسخة من الاختبار.',
            'quiz' => $this->detail($copy),
        ], 201);
    }

    /**
     * PUT /admin/quizzes/{id}/questions
     * Replace the quiz's question list (order = array order).
     */
    public function syncQuestions(Request $request, int $id): JsonResponse
    {
        $validated = $request->validate([
            'questions' => ['present', 'array', 'max:300'],
            'questions.*.question_id' => ['required', 'integer', 'distinct', Rule::exists('questions', 'id')->whereNull('deleted_at')],
            'questions.*.points_override' => ['nullable', 'integer', 'min:1', 'max:1000'],
        ]);

        $quiz = Quiz::findOrFail($id);

        if ($validated['questions'] === [] && $quiz->status === QuizStatus::Published) {
            throw ValidationException::withMessages([
                'questions' => ['لا يمكن إفراغ اختبار منشور من الأسئلة. أعده إلى المسودات أولاً.'],
            ]);
        }

        $sync = [];
        foreach (array_values($validated['questions']) as $index => $item) {
            $sync[$item['question_id']] = [
                'order_number' => $index + 1,
                'points_override' => $item['points_override'] ?? null,
            ];
        }

        $quiz->questions()->sync($sync);

        return response()->json([
            'message' => 'تم حفظ أسئلة الاختبار.',
            'quiz' => $this->detail($quiz),
        ]);
    }

    public function analytics(int $id, QuizAnalyticsService $analytics): JsonResponse
    {
        return response()->json($analytics->forQuiz(Quiz::findOrFail($id)));
    }

    private function detail(Quiz $quiz): array
    {
        $quiz = Quiz::with(['lesson:id,title,course_id', 'course:id,title', 'questions.options', 'questions.media'])
            ->withCount(['questions', 'attempts'])
            ->findOrFail($quiz->id);

        $quiz->total_points = $quiz->questions->sum(fn (Question $q) => $q->pointsAvailable());

        return Present::quiz($quiz) + [
            'questions' => $quiz->questions->map(fn (Question $q) => Present::adminQuestion($q))->values()->all(),
        ];
    }
}
