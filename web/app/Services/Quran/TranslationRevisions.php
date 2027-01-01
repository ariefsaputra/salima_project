<?php

namespace App\Services\Quran;

/**
 * Pengganti dan catatan untuk ayat sifat Allah, dari config/quran_translation.php.
 *
 * Teks provider tidak diubah. Revisinya dikirim di field terpisah beserta
 * sumbernya, supaya aplikasi lama tidak menampilkannya sebagai King Fahad.
 */
class TranslationRevisions
{
    /**
     * @return array{text: ?string, adapted: bool, source: ?array, note: ?string}|null
     */
    public function find(int $resourceId, string $verseKey): ?array
    {
        if ($resourceId !== config('quran_translation.resource_id')) {
            return null;
        }

        $replacement = config('quran_translation.replacements')[$verseKey] ?? null;
        $note = config('quran_translation.notes')[$verseKey] ?? null;

        if ($replacement === null && $note === null) {
            return null;
        }

        return [
            'text' => $replacement['text'] ?? null,
            'adapted' => isset($replacement['original']),
            'source' => $replacement === null
                ? null
                : config('quran_translation.sources')[$replacement['source']],
            'note' => $note,
        ];
    }

    /**
     * Tambahkan `revision` pada terjemahan di dalam jawaban verses/by-*.
     */
    public function addTo(array $response): array
    {
        if (isset($response['verse'])) {
            $response['verse'] = $this->addToVerse($response['verse']);
        }

        if (isset($response['verses'])) {
            $response['verses'] = array_map($this->addToVerse(...), $response['verses']);
        }

        return $response;
    }

    private function addToVerse(array $verse): array
    {
        foreach ($verse['translations'] ?? [] as $i => $translation) {
            $revision = $this->find($translation['resource_id'] ?? 0, $verse['verse_key'] ?? '');

            if ($revision !== null) {
                $verse['translations'][$i]['revision'] = $revision;
            }
        }

        return $verse;
    }
}
