<?php

namespace App\Services\Me;

use App\Models\QuranProgressMark;
use App\Models\QuranProgressTarget;
use App\Models\User;
use App\Services\Me\Concerns\ResolvesClientChanges;
use Illuminate\Support\Collection;

/**
 * Progres mengaji: halaman yang dibaca per khatam, ayat yang dihafal, kapan
 * tiap surah terakhir diulang, dan target hariannya.
 */
class QuranProgressService
{
    use ResolvesClientChanges;

    public const KHATAM = 'khatam';

    public const TAHFIDZ = 'tahfidz';

    public const MURAJAAH = 'murajaah';

    public const KINDS = [self::KHATAM, self::TAHFIDZ, self::MURAJAAH];

    public const TOTAL_PAGES = 604;

    public const MAX_KHATAM = 1000;

    private const TIME_FORMAT = 'Y-m-d\TH:i:s.vP';

    /**
     * @return Collection<int, QuranProgressMark>
     */
    public function marks(User $user): Collection
    {
        return QuranProgressMark::query()
            ->where('user_id', $user->id)
            ->where('is_marked', true)
            ->orderBy('group_number')
            ->orderBy('marked_on')
            ->orderBy('item_number')
            ->get();
    }

    /**
     * @return Collection<string, QuranProgressTarget> per jenis
     */
    public function targets(User $user): Collection
    {
        return QuranProgressTarget::query()->where('user_id', $user->id)->get()->keyBy('kind');
    }

    /**
     * @param  list<array{kind: string, group: int, item: int, marked: bool, date: string, updated_at: string}>  $changes  sudah tervalidasi
     */
    public function applyChanges(User $user, array $changes): void
    {
        if ($changes === []) {
            return;
        }

        $this->serialized($user, function () use ($user, $changes): void {
            $known = QuranProgressMark::query()
                ->where('user_id', $user->id)
                ->whereIn('kind', array_unique(array_column($changes, 'kind')))
                ->whereIn('group_number', array_unique(array_column($changes, 'group')))
                ->get()
                ->mapWithKeys(fn (QuranProgressMark $mark) => ["{$mark->kind}:{$mark->group_number}:{$mark->item_number}" => [
                    'is_marked' => $mark->is_marked,
                    'marked_on' => $mark->markedOn(),
                    'at' => $mark->changed_at,
                ]])
                ->all();

            $rows = [];

            foreach ($changes as $change) {
                $key = "{$change['kind']}:{$change['group']}:{$change['item']}";
                $changedAt = $this->changedAt($change['updated_at']);
                $current = $known[$key] ?? null;

                if ($current !== null && $changedAt->lt($current['at'])) {
                    continue;
                }

                $isMarked = (bool) $change['marked'];
                // Halaman atau ayat yang sudah ditandai, misalnya dari HP lain,
                // tetap dihitung pada hari pertamanya. Murajaah sebaliknya:
                // yang dicatat adalah pengulangan terakhir.
                $keepsDate = $isMarked && ($current['is_marked'] ?? false) && $change['kind'] !== self::MURAJAAH;
                $markedOn = $keepsDate ? $current['marked_on'] : $change['date'];

                $known[$key] = ['is_marked' => $isMarked, 'marked_on' => $markedOn, 'at' => $changedAt];
                $rows[$key] = [
                    'user_id' => $user->id,
                    'kind' => $change['kind'],
                    'group_number' => $change['group'],
                    'item_number' => $change['item'],
                    'is_marked' => $isMarked,
                    'marked_on' => $markedOn,
                    'changed_at' => $changedAt->format('Y-m-d H:i:s.v'),
                ];
            }

            foreach (array_chunk($rows, 500) as $chunk) {
                QuranProgressMark::query()->upsert(
                    $chunk,
                    ['user_id', 'kind', 'group_number', 'item_number'],
                    ['is_marked', 'marked_on', 'changed_at']
                );
            }
        });
    }

    /**
     * @param  array<string, mixed>  $settings  sudah tervalidasi
     */
    public function saveTarget(User $user, string $kind, array $settings, string $updatedAt): void
    {
        $this->serialized($user, function () use ($user, $kind, $settings, $updatedAt): void {
            $changedAt = $this->changedAt($updatedAt);
            $target = $this->targets($user)->get($kind)
                ?? new QuranProgressTarget(['user_id' => $user->id, 'kind' => $kind]);

            if ($target->exists && $changedAt->lt($target->changed_at)) {
                return;
            }

            $target->fill(['settings' => $settings, 'changed_at' => $changedAt])->save();
        });
    }

    /**
     * Menyalin progres $from ke $to. Bacaannya masuk mulai dari khatam yang
     * sedang berjalan di $to. Tanda yang dibatalkan tidak ikut disalin.
     */
    public function copy(User $from, User $to): void
    {
        $marks = $this->marks($from);
        $mine = $this->completedKhatams($marks);
        $theirs = $this->completedKhatams($this->marks($to));

        // HP yang sesinya berakhir mengirim ulang isinya sebagai tamu. Khatam
        // yang sama persis tidak boleh tercatat dua kali saat masuk lagi.
        $shared = 0;
        while (isset($mine[$shared], $theirs[$shared]) && $mine[$shared] === $theirs[$shared]) {
            $shared++;
        }
        $offset = count($theirs) - $shared;

        $this->applyChanges($to, $marks->map(fn (QuranProgressMark $mark) => [
            'kind' => $mark->kind,
            'group' => $mark->group_number
                + ($mark->kind === self::KHATAM && $mark->group_number > $shared ? $offset : 0),
            'item' => $mark->item_number,
            'marked' => true,
            'date' => $mark->markedOn(),
            'updated_at' => $mark->changed_at->format(self::TIME_FORMAT),
        ])->all());

        foreach ($this->targets($from) as $kind => $target) {
            $this->saveTarget($to, $kind, $target->settings, $target->changed_at->format(self::TIME_FORMAT));
        }
    }

    /**
     * Tanggal baca per halaman untuk setiap khatam yang sudah selesai.
     *
     * @param  Collection<int, QuranProgressMark>  $marks
     * @return list<array<int, string>>
     */
    private function completedKhatams(Collection $marks): array
    {
        $khatams = $marks->where('kind', self::KHATAM)->groupBy('group_number');
        $completed = [];

        while ($khatams->get(count($completed) + 1)?->count() === self::TOTAL_PAGES) {
            $completed[] = $khatams->get(count($completed) + 1)
                ->mapWithKeys(fn (QuranProgressMark $mark) => [$mark->item_number => $mark->markedOn()])
                ->sortKeys()
                ->all();
        }

        return $completed;
    }
}
