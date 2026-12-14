<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\QuestionRequest;
use App\Http\Resources\Present;
use App\Models\Question;
use App\Models\QuestionMedia;
use App\Support\ApiPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class QuestionController extends Controller
{
    /** GET /admin/questions — the question bank. */
    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search', ''));

        $questions = Question::with(['options', 'media'])
            ->withCount('quizzes')
            ->when($request->filled('type'), fn ($q) => $q->where('type', $request->query('type')))
            ->when($request->filled('difficulty'), fn ($q) => $q->where('difficulty', $request->query('difficulty')))
            ->when($search !== '', fn ($q) => $q->where('content', 'like', "%{$search}%"))
            ->latest('id')
            ->paginate(min(200, max(1, $request->integer('per_page', 20))));

        return response()->json(ApiPaginator::envelope($questions, fn (Question $q) => Present::adminQuestion($q)));
    }

    public function store(QuestionRequest $request): JsonResponse
    {
        $question = DB::transaction(function () use ($request) {
            $question = Question::create($this->attributes($request) + ['created_by' => $request->user()->id]);
            $question->options()->createMany($request->optionRows());
            $this->storeMedia($request, $question);

            return $question;
        });

        return response()->json([
            'message' => 'تمت إضافة السؤال.',
            'question' => Present::adminQuestion($question->load(['options', 'media'])),
        ], 201);
    }

    /**
     * Options are matched positionally and updated in place where possible, so
     * that answers already given by students keep pointing at valid options.
     */
    public function update(QuestionRequest $request, int $id): JsonResponse
    {
        $question = Question::with('options')->findOrFail($id);

        DB::transaction(function () use ($request, $question) {
            $question->update($this->attributes($request));

            $rows = $request->optionRows();
            $existing = $question->options->values();

            foreach ($rows as $index => $row) {
                if ($option = $existing->get($index)) {
                    $option->update($row);
                } else {
                    $question->options()->create($row);
                }
            }

            $existing->slice(count($rows))->each->delete();

            $this->storeMedia($request, $question);
        });

        return response()->json([
            'message' => 'تم تحديث السؤال.',
            'question' => Present::adminQuestion($question->fresh(['options', 'media'])),
        ]);
    }

    /** Soft delete: past attempts keep their history. The question leaves every quiz. */
    public function destroy(int $id): JsonResponse
    {
        $question = Question::findOrFail($id);

        DB::transaction(function () use ($question) {
            $question->quizzes()->detach();
            $question->delete();
        });

        return response()->json(['message' => 'تم حذف السؤال.']);
    }

    public function destroyMedia(int $id, int $mediaId): JsonResponse
    {
        QuestionMedia::where('question_id', $id)->findOrFail($mediaId)->delete();

        return response()->json(['message' => 'تم حذف الملف.']);
    }

    private function attributes(QuestionRequest $request): array
    {
        $data = $request->validated();

        return [
            'type' => $data['type'],
            'content' => $data['content'],
            'explanation' => $data['explanation'] ?? null,
            'hint' => $data['hint'] ?? null,
            'difficulty' => $data['difficulty'] ?? 'medium',
            'points' => (int) $data['points'],
        ];
    }

    private function storeMedia(QuestionRequest $request, Question $question): void
    {
        foreach ($request->file('media', []) as $file) {
            $mime = (string) $file->getMimeType();

            $question->media()->create([
                'type' => str_starts_with($mime, 'image') ? 'image' : (str_starts_with($mime, 'audio') ? 'audio' : 'video'),
                'file_path' => $file->store("quiz-media/{$question->id}", 'public'),
                'mime_type' => $mime,
                'file_size' => $file->getSize(),
            ]);
        }
    }
}
