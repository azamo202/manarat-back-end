<?php

namespace App\Notifications;

use App\Models\QuizResult;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/**
 * Delivered synchronously (no queue worker on the current hosting).
 * E-mail is opt-in through MANARAT_MAIL_NOTIFICATIONS so that a missing
 * mail server can never slow down or break a quiz submission.
 */
class QuizResultNotification extends Notification
{
    public function __construct(public readonly QuizResult $result) {}

    public function via(object $notifiable): array
    {
        return config('manarat.mail_notifications') ? ['database', 'mail'] : ['database'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $quiz = $this->result->quiz;

        $mail = (new MailMessage)
            ->subject($this->result->passed ? 'مبارك! اجتزت الاختبار' : 'نتيجة الاختبار')
            ->greeting("السلام عليكم {$notifiable->full_name}،")
            ->line($this->message());

        if ($quiz?->show_score_after_submit) {
            $mail->line("نتيجتك: {$this->result->percentage}% (درجة النجاح: {$quiz->passing_score}%).");
        }

        return $mail->line('نسأل الله لك التوفيق والسداد.');
    }

    public function toArray(object $notifiable): array
    {
        return [
            'type' => $this->result->passed ? 'quiz_passed' : 'quiz_failed',
            'quiz_id' => $this->result->quiz_id,
            'result_id' => $this->result->id,
            'title' => $this->result->passed ? 'اجتزت الاختبار' : 'نتيجة الاختبار',
            'message' => $this->message(),
        ];
    }

    private function message(): string
    {
        $title = $this->result->quiz?->title ?? 'الاختبار';

        return $this->result->passed
            ? "مبارك! لقد اجتزت اختبار «{$title}» بنجاح."
            : "لم تجتز اختبار «{$title}» هذه المرة. راجع الدرس وحاول مجدداً.";
    }
}
