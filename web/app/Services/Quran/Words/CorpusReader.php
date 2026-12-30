<?php

namespace App\Services\Quran\Words;

use Generator;
use RuntimeException;

/**
 * Membaca berkas Quranic Arabic Corpus 0.4. Setiap barisnya satu bagian kata:
 * lokasi (surah:ayat:kata:bagian), bentuk, golongan, lalu ciri-cirinya.
 */
class CorpusReader
{
    private const LINE = '/^\((\d+):(\d+):(\d+):(\d+)\)\t([^\t]*)\t([^\t]+)\t(.+)$/';

    /**
     * @return Generator<int, array{chapter_id: int, verse_number: int, position: int, root: ?string, segments: array}>
     */
    public function words(string $path): Generator
    {
        $file = is_file($path) ? fopen($path, 'r') : false;

        if ($file === false) {
            throw new RuntimeException("Berkas korpus tidak ditemukan: {$path}");
        }

        $word = null;

        try {
            while (($line = fgets($file)) !== false) {
                $line = rtrim($line, "\r\n");

                if ($line === '' || $line[0] !== '(') {
                    // Pemberitahuan hak cipta dan judul kolom.
                    continue;
                }

                if (! preg_match(self::LINE, $line, $part)) {
                    throw new RuntimeException("Baris korpus tidak dikenali: {$line}");
                }

                [$chapter, $verse, $position] = [(int) $part[1], (int) $part[2], (int) $part[3]];

                if ($word === null || [$word['chapter_id'], $word['verse_number'], $word['position']] !== [$chapter, $verse, $position]) {
                    if ($word !== null) {
                        yield $word;
                    }

                    $word = [
                        'chapter_id' => $chapter,
                        'verse_number' => $verse,
                        'position' => $position,
                        'root' => null,
                        'segments' => [],
                    ];
                }

                $features = explode('|', $part[7]);
                $word['segments'][] = ['form' => $part[5], 'tag' => $part[6], 'features' => $features];

                foreach ($features as $feature) {
                    if (str_starts_with($feature, 'ROOT:')) {
                        $word['root'] ??= substr($feature, 5);
                    }
                }
            }
        } finally {
            fclose($file);
        }

        if ($word !== null) {
            yield $word;
        }
    }
}
