<?php

namespace App\Support;

/**
 * Normalises free-text answers so that grading is tolerant of the usual
 * Arabic typing variations (diacritics, hamza forms, ta marbuta, digits…).
 */
final class TextNormalizer
{
    public static function normalize(mixed $value): string
    {
        if (! is_scalar($value)) {
            return '';
        }

        $text = trim((string) $value);

        // Diacritics (tashkeel), superscript alef and tatweel.
        $text = preg_replace('/[\x{064B}-\x{065F}\x{0670}\x{0640}]/u', '', $text) ?? $text;

        $text = strtr($text, [
            'أ' => 'ا', 'إ' => 'ا', 'آ' => 'ا', 'ٱ' => 'ا',
            'ى' => 'ي',
            'ة' => 'ه',
            '٠' => '0', '١' => '1', '٢' => '2', '٣' => '3', '٤' => '4',
            '٥' => '5', '٦' => '6', '٧' => '7', '٨' => '8', '٩' => '9',
        ]);

        // Punctuation and symbols carry no meaning for short answers.
        $text = preg_replace('/[\p{P}\p{S}]+/u', ' ', $text) ?? $text;
        $text = preg_replace('/\s+/u', ' ', $text) ?? $text;

        return mb_strtolower(trim($text));
    }

    /**
     * An accepted-answer cell may list alternatives separated by "|".
     *
     * @return list<string>
     */
    public static function alternatives(mixed $value): array
    {
        $parts = is_scalar($value) ? explode('|', (string) $value) : [];

        return array_values(array_filter(
            array_map(self::normalize(...), $parts),
            static fn (string $part): bool => $part !== '',
        ));
    }

    public static function matches(mixed $given, mixed $accepted): bool
    {
        $given = self::normalize($given);

        return $given !== '' && in_array($given, self::alternatives($accepted), true);
    }
}
