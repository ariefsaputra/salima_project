<?php

namespace App\Http\Controllers\Api\V1\Me;

use App\Http\Controllers\Controller;
use App\Models\QuranProgressMark;
use App\Models\QuranProgressTarget;
use App\Rules\ClientTimestamp;
use App\Services\Me\QuranProgressService;
use App\Services\Quran\VerseKey;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Collection;
use Illuminate\Validation\Rule;

class ProgressController extends Controller
{
    private const TIME_FORMAT = 'Y-m-d\TH:i:s.v\Z';

    public function __construct(
        private readonly QuranProgressService $progress
    ) {}

    /**
     * GET /me/quran/progress
     */
    public function show(Request $request): JsonResponse
    {
        return $this->respond($request);
    }

    /**
     * POST /me/quran/progress/sync
     *
     * Menerima perubahan yang dibuat saat offline, lalu mengembalikan seluruh
     * progres. Aplikasi cukup mengganti data lokalnya dengan hasil ini.
     */
    public function sync(Request $request): JsonResponse
    {
        $data = $request->validate([
            'changes' => ['present', 'list', 'max:500'],
            'changes.*' => ['array', $this->existingItem(...)],
            'changes.*.kind' => ['required', 'string', Rule::in(QuranProgressService::KINDS)],
            'changes.*.group' => ['required', 'integer', 'between:1,'.QuranProgressService::MAX_KHATAM],
            'changes.*.item' => ['required', 'integer', 'between:0,'.QuranProgressService::TOTAL_PAGES],
            'changes.*.marked' => ['required', 'boolean'],
            'changes.*.date' => ['required', 'date_format:Y-m-d', 'after:2000-01-01'],
            'changes.*.updated_at' => ['required', new ClientTimestamp],

            'targets' => ['sometimes', 'array:khatam,tahfidz'],
            'targets.*.updated_at' => ['required', new ClientTimestamp],
            // Null berarti pengguna memilih tanpa target.
            'targets.khatam' => ['sometimes', 'array'],
            'targets.khatam.daily_pages' => ['present_with:targets.khatam', 'nullable', 'integer', 'between:1,'.QuranProgressService::TOTAL_PAGES],
            'targets.tahfidz' => ['sometimes', 'array'],
            'targets.tahfidz.scope' => ['required_with:targets.tahfidz', Rule::in(['juz', 'surah', 'quran'])],
            'targets.tahfidz.number' => [
                'required_if:targets.tahfidz.scope,juz,surah',
                'nullable',
                'integer',
                'min:1',
                'max:'.($request->input('targets.tahfidz.scope') === 'juz' ? 30 : 114),
            ],
            'targets.tahfidz.from_last' => ['required_with:targets.tahfidz', 'boolean'],
            'targets.tahfidz.daily_verses' => ['required_with:targets.tahfidz', 'integer', 'between:1,286'],
        ]);

        $this->progress->applyChanges($request->user(), $data['changes']);

        foreach ($data['targets'] ?? [] as $kind => $target) {
            $this->progress->saveTarget(
                $request->user(),
                $kind,
                Arr::except($target, 'updated_at'),
                $target['updated_at'],
            );
        }

        return $this->respond($request);
    }

    private function existingItem(string $attribute, mixed $change, Closure $fail): void
    {
        $group = is_array($change) ? ($change['group'] ?? null) : null;
        $item = is_array($change) ? ($change['item'] ?? null) : null;

        // Bentuk yang salah dilaporkan oleh aturan per kolom.
        if (! is_int($group) || ! is_int($item)) {
            return;
        }

        $exists = match ($change['kind'] ?? null) {
            QuranProgressService::KHATAM => $item >= 1,
            QuranProgressService::TAHFIDZ => VerseKey::tryParse("{$group}:{$item}") !== null,
            QuranProgressService::MURAJAAH => $group <= 114 && $item === 0,
            default => true,
        };

        if (! $exists) {
            $fail('Halaman, ayat, atau surah tidak ditemukan.');
        }
    }

    private function respond(Request $request): JsonResponse
    {
        $marks = $this->progress->marks($request->user());
        $targets = $this->progress->targets($request->user());
        $latest = $marks->max('changed_at');

        return response()->json([
            'success' => true,
            'data' => [
                ...Arr::mapWithKeys(QuranProgressService::KINDS, fn (string $kind) => [
                    $kind => $this->groups($marks->where('kind', $kind)),
                ]),
                'targets' => Arr::mapWithKeys(
                    [QuranProgressService::KHATAM, QuranProgressService::TAHFIDZ],
                    fn (string $kind) => [$kind => $this->target($targets->get($kind))]
                ),
                // Perubahan berikutnya di HP harus lebih baru daripada ini,
                // walau jam HP-nya tertinggal.
                'latest_at' => $latest?->utc()->format(self::TIME_FORMAT),
            ],
        ]);
    }

    /**
     * Dikelompokkan per hari supaya tetap kecil: satu khatam berisi 604 halaman.
     */
    private function groups(Collection $marks): Collection
    {
        return $marks
            ->groupBy('group_number')
            ->map(fn (Collection $group, int $number) => [
                'group' => $number,
                'days' => $group
                    ->groupBy(fn (QuranProgressMark $mark) => $mark->markedOn())
                    ->map(fn (Collection $day, string $date) => [
                        'date' => $date,
                        'items' => $day->pluck('item_number')->all(),
                    ])
                    ->values(),
            ])
            ->values();
    }

    private function target(?QuranProgressTarget $target): ?array
    {
        return $target === null ? null : [
            ...$target->settings,
            'updated_at' => $target->changed_at->utc()->format(self::TIME_FORMAT),
        ];
    }
}
