<?php

namespace App\Services\Quran;

use DOMDocument;
use DOMElement;
use DOMNode;
use DOMText;
use DOMXPath;

class TafsirContentNormalizer
{
    /**
     * Elemen yang harus dihapus beserta seluruh isinya.
     */
    private const FORBIDDEN_TAGS = [
        'script',
        'style',
        'iframe',
        'object',
        'embed',
        'applet',
        'form',
        'input',
        'button',
        'textarea',
        'select',
        'option',
        'meta',
        'link',
        'base',
    ];

    public function normalize(?string $html): array
    {
        if (blank($html)) {
            return $this->emptyResult();
        }

        $previousSetting = libxml_use_internal_errors(true);

        try {
            $document = new DOMDocument('1.0', 'UTF-8');

            $loaded = $document->loadHTML(
                '<?xml encoding="UTF-8">' .
                    '<div id="salima-root">' . $html . '</div>',
                LIBXML_HTML_NOIMPLIED | LIBXML_HTML_NODEFDTD
            );

            if (!$loaded) {
                return $this->emptyResult();
            }

            $xpath = new DOMXPath($document);

            $root = $xpath->query('//*[@id="salima-root"]')->item(0);

            if (!$root instanceof DOMElement) {
                return $this->emptyResult();
            }

            $this->sanitizeNode($root);

            $blocks = $this->parseContainer($root);

            return [
                'blocks' => $blocks,
                'plain_text' => $this->buildPlainText($blocks),
            ];
        } finally {
            libxml_clear_errors();
            libxml_use_internal_errors($previousSetting);
        }
    }

    private function emptyResult(): array
    {
        return [
            'blocks' => [],
            'plain_text' => '',
        ];
    }

    /**
     * Membersihkan elemen berbahaya dan seluruh atribut HTML.
     *
     * Karena output normalizer hanya menggunakan teks,
     * atribut HTML tidak diperlukan.
     */
    private function sanitizeNode(DOMNode $node): void
    {
        $children = [];

        foreach ($node->childNodes as $child) {
            $children[] = $child;
        }

        foreach ($children as $child) {
            if ($child instanceof DOMElement) {
                $tag = strtolower($child->tagName);

                if (in_array($tag, self::FORBIDDEN_TAGS, true)) {
                    $node->removeChild($child);
                    continue;
                }

                // Hapus seluruh atribut, termasuk onclick,
                // onerror, href, src, dan style.
                while ($child->attributes->length > 0) {
                    $child->removeAttributeNode(
                        $child->attributes->item(0)
                    );
                }

                $this->sanitizeNode($child);
                continue;
            }

            if ($child->nodeType === XML_COMMENT_NODE) {
                $node->removeChild($child);
            }
        }
    }

    /**
     * Membaca seluruh block dalam container.
     */
    private function parseContainer(DOMNode $container): array
    {
        $blocks = [];

        foreach ($container->childNodes as $node) {
            if ($node instanceof DOMText) {
                $text = $this->cleanText($node->textContent);

                if ($text !== '') {
                    $blocks[] = [
                        'type' => 'paragraph',
                        'text' => $text,
                    ];
                }

                continue;
            }

            if (!$node instanceof DOMElement) {
                continue;
            }

            $tag = strtolower($node->tagName);

            // Heading H1 sampai H6.
            if (preg_match('/^h([1-6])$/', $tag, $matches)) {
                $text = $this->getInlineText($node);

                if ($text !== '') {
                    $blocks[] = [
                        'type' => 'heading',
                        'level' => (int) $matches[1],
                        'text' => $text,
                    ];
                }

                continue;
            }

            // Paragraf.
            if ($tag === 'p') {
                $text = $this->getInlineText($node);

                if ($text !== '') {
                    $blocks[] = [
                        'type' => 'paragraph',
                        'text' => $text,
                    ];
                }

                continue;
            }

            // Kutipan.
            if ($tag === 'blockquote') {
                $text = $this->getInlineText($node);

                if ($text !== '') {
                    $blocks[] = [
                        'type' => 'blockquote',
                        'text' => $text,
                    ];
                }

                continue;
            }

            // Daftar.
            if (in_array($tag, ['ul', 'ol'], true)) {
                $list = $this->parseList($node);

                if (!empty($list['items'])) {
                    $blocks[] = $list;
                }

                continue;
            }

            // Elemen pembungkus lainnya.
            $blocks = array_merge(
                $blocks,
                $this->parseContainer($node)
            );
        }

        return $blocks;
    }

    /**
     * Membaca daftar termasuk nested list.
     */
    private function parseList(DOMElement $element): array
    {
        $items = [];

        foreach ($element->childNodes as $child) {
            if (
                !$child instanceof DOMElement ||
                strtolower($child->tagName) !== 'li'
            ) {
                continue;
            }

            $text = $this->getInlineText(
                $child,
                excludeNestedLists: true
            );

            $nestedLists = [];

            foreach ($child->childNodes as $nested) {
                if (
                    $nested instanceof DOMElement &&
                    in_array(
                        strtolower($nested->tagName),
                        ['ul', 'ol'],
                        true
                    )
                ) {
                    $nestedList = $this->parseList($nested);

                    if (!empty($nestedList['items'])) {
                        $nestedLists[] = $nestedList;
                    }
                }
            }

            if ($text !== '' || !empty($nestedLists)) {
                $items[] = [
                    'text' => $text,
                    'children' => $nestedLists,
                ];
            }
        }

        return [
            'type' => 'list',
            'ordered' => strtolower($element->tagName) === 'ol',
            'items' => $items,
        ];
    }

    /**
     * Mengambil teks inline tanpa markup HTML.
     * Menjaga batas antar-elemen agar kata tidak menempel.
     */
    private function getInlineText(
        DOMNode $node,
        bool $excludeNestedLists = false
    ): string {
        $parts = [];

        foreach ($node->childNodes as $child) {
            if ($child instanceof DOMText) {
                $parts[] = $child->textContent;
                continue;
            }

            if (!$child instanceof DOMElement) {
                continue;
            }

            $tag = strtolower($child->tagName);

            if (
                $excludeNestedLists &&
                in_array($tag, ['ul', 'ol'], true)
            ) {
                continue;
            }

            if ($tag === 'br') {
                $parts[] = "\n";
                continue;
            }

            $parts[] = $this->getInlineText(
                $child,
                $excludeNestedLists
            );
        }

        return $this->cleanText(
            implode(' ', $parts)
        );
    }

    /**
     * Membersihkan whitespace tanpa merusak teks Arab.
     */
    private function cleanText(string $text): string
    {
        $text = html_entity_decode(
            $text,
            ENT_QUOTES | ENT_HTML5,
            'UTF-8'
        );

        $text = str_replace(
            ["\xC2\xA0", "\r\n", "\r"],
            [' ', "\n", "\n"],
            $text
        );

        // Perbaiki spasi yang hilang setelah tanda baca.
        // Contoh: "Qur'an.It" menjadi "Qur'an. It"
        // Tidak mengubah teks Arab.
        $text = preg_replace(
            '/(?<=[.!?])(?=[A-Z])/u',
            ' ',
            $text
        ) ?? $text;

        $lines = preg_split('/\n+/', $text) ?: [];

        $lines = array_map(
            fn($line) => trim(
                preg_replace('/[ \t]+/u', ' ', $line) ?? ''
            ),
            $lines
        );

        return trim(
            implode(
                "\n",
                array_filter(
                    $lines,
                    fn($line) => $line !== ''
                )
            )
        );
    }

    /**
     * Menghasilkan teks biasa dari seluruh struktur blocks.
     */
    private function buildPlainText(array $blocks): string
    {
        $texts = [];

        foreach ($blocks as $block) {
            if (!empty($block['text'])) {
                $texts[] = $block['text'];
            }

            if (($block['type'] ?? null) !== 'list') {
                continue;
            }

            foreach ($block['items'] ?? [] as $item) {
                if (!empty($item['text'])) {
                    $texts[] = $item['text'];
                }

                if (!empty($item['children'])) {
                    $texts[] = $this->buildPlainText(
                        $item['children']
                    );
                }
            }
        }

        return implode(
            "\n\n",
            array_filter($texts, fn($text) => $text !== '')
        );
    }
}
