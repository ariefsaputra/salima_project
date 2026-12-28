<?php

namespace Tests\Unit;

use App\Services\Quran\TafsirContentNormalizer;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class TafsirContentNormalizerTest extends TestCase
{
    public static function inlineCases(): array
    {
        return [
            'kata Arab dalam p' => ['<p><span>ال</span>كتاب</p>', ['الكتاب']],
            'kata Arab tanpa p' => ['<span>ال</span>كتاب', ['الكتاب']],
            'kata Arab dalam div' => ['<div><span>ال</span>كتاب</div>', ['الكتاب']],
            'tanda baca' => ['<p>See <i>Allah</i>, world</p>', ['See Allah, world']],
            'spasi di dalam tag' => ['<p><b>Hello </b>world</p>', ['Hello world']],
            'spasi di luar tag' => ['<p><b>Hello</b> <i>world</i></p>', ['Hello world']],
            'inline bersarang' => ['<p><b><i>ال</i>كت</b>اب</p>', ['الكتاب']],
            'teks tanpa pembungkus' => ['text <b>bold</b> tail', ['text bold tail']],
            'catatan kaki' => ['<p>kata<sup>1</sup> lain</p>', ['kata 1 lain']],
            'block tetap terpisah' => ['<div>satu</div><div>dua</div>', ['satu', 'dua']],
            'br antar paragraf' => ['satu<br><br>dua', ['satu', 'dua']],
            'br di dalam p' => ['<p>satu<br>dua</p>', ["satu\ndua"]],
            'span membungkus p' => ['<span><p>satu</p><p>dua</p></span>', ['satu', 'dua']],
            'p dalam blockquote' => ['<blockquote><p>satu</p><p>dua</p></blockquote>', ['satu dua']],
            'script dibuang' => ['<p>aman<script>x()</script></p>', ['aman']],
        ];
    }

    #[DataProvider('inlineCases')]
    public function test_text_is_joined_without_splitting_words(string $html, array $expected): void
    {
        $result = (new TafsirContentNormalizer)->normalize($html);

        $this->assertSame($expected, array_column($result['blocks'], 'text'));
        $this->assertSame(implode("\n\n", $expected), $result['plain_text']);
    }

    public function test_nested_list_structure_is_preserved(): void
    {
        $result = (new TafsirContentNormalizer)
            ->normalize('<ul><li>sa<b>tu</b><ol><li>anak</li></ol></li></ul>');

        $this->assertSame([[
            'type' => 'list',
            'ordered' => false,
            'items' => [[
                'text' => 'satu',
                'children' => [[
                    'type' => 'list',
                    'ordered' => true,
                    'items' => [['text' => 'anak', 'children' => []]],
                ]],
            ]],
        ]], $result['blocks']);
    }
}
