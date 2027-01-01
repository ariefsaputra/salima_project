import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../dzikir/presentation/widgets/hadith_source.dart';
import 'hijri_calendar.dart';

/// Warna tanda di kalender dan judul penjelasannya.
Color _colorOf(HijriEventKind kind) => switch (kind) {
  HijriEventKind.raya => AppColors.warning,
  HijriEventKind.sunnah => AppColors.success,
  HijriEventKind.wajib => AppColors.forestGreen,
  HijriEventKind.dilarang => AppColors.error,
};

class HijriCalendarScreen extends ConsumerWidget {
  const HijriCalendarScreen({super.key, this.today});

  /// Diisi oleh tes. Biasanya tanggal hari ini.
  final DateTime? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calendar = ref.watch(hijriCalendarProvider);
    if (calendar.value case final calendar?) {
      return _Calendar(calendar: calendar, today: today ?? DateTime.now());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Kalender Hijriah')),
      body: Center(
        child: calendar.hasError
            ? const Text('Kalender tidak dapat dibuka.')
            : const CircularProgressIndicator(),
      ),
    );
  }
}

/// Kalender memenuhi layar. Penjelasannya baru muncul saat tanggal diketuk.
class _Calendar extends StatefulWidget {
  const _Calendar({required this.calendar, required this.today});

  final HijriCalendar calendar;
  final DateTime today;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  /// Null jika data kalender di aplikasi ini sudah habis.
  late final int? _current = widget.calendar.indexOf(widget.today);
  late int _index = _current ?? widget.calendar.months.length - 1;

  HijriMonth get _month => widget.calendar.months[_index];

  void _open(int index) {
    if (index < 0 || index >= widget.calendar.months.length) return;
    setState(() => _index = index);
  }

  void _showDay(int day) {
    final month = _month;
    final date = month.dateOf(day);
    _showNotes(
      context,
      title: '$day ${month.label}',
      subtitle: '${dayName(date)}, ${dateLabel(date)}',
      events: [
        ...widget.calendar.eventsOn(month, day),
        // Ramadan tidak ditandai, karena berlaku sebulan penuh.
        for (final event in widget.calendar.eventsIn(month))
          if (event.kind == HijriEventKind.wajib) event,
      ],
    );
  }

  void _showMonthNotes() => _showNotes(
    context,
    title: _month.label,
    subtitle: 'Puasa yang harinya tidak ditandai di kalender',
    events: [
      for (final event in widget.calendar.eventsIn(_month))
        if (!event.isMarked) event,
    ],
    footer:
        'Kalender dihitung dengan kriteria Kementerian Agama (MABIMS). Awal '
        'Ramadan, Syawal, dan Zulhijah ditetapkan lewat sidang isbat, '
        'sehingga dapat berbeda sehari. Tanggal hijriah berganti saat '
        'Magrib; di sini ditulis menurut siang harinya.',
  );

  @override
  Widget build(BuildContext context) {
    final month = _month;
    final awaitsIsbat =
        month.decidedByIsbat && month.start.isAfter(widget.today);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender Hijriah'),
        actions: [
          if (_current case final current? when current != _index)
            TextButton(
              onPressed: () => _open(current),
              child: const Text('Hari ini'),
            ),
          IconButton(
            tooltip: 'Keterangan bulan ini',
            icon: const Icon(AppIcons.info),
            color: AppColors.forestGreen,
            onPressed: _showMonthNotes,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: GestureDetector(
          onHorizontalDragEnd: (details) {
            final speed = details.primaryVelocity ?? 0;
            if (speed.abs() > 200) _open(_index + (speed < 0 ? 1 : -1));
          },
          // Daerah kosong di kalender juga dapat digeser.
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    _MonthBar(
                      month: month,
                      onPrevious: _index == 0 ? null : () => _open(_index - 1),
                      onNext: _index == widget.calendar.months.length - 1
                          ? null
                          : () => _open(_index + 1),
                    ),
                    if (awaitsIsbat)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Perkiraan, menunggu sidang isbat',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: const Color(0xFF7A5A16),
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _MonthGrid(
                        month: month,
                        events: {
                          for (var day = 1; day <= month.length; day++)
                            day: widget.calendar.eventsOn(month, day),
                        },
                        today: month.dayOf(widget.today),
                        onTap: _showDay,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final HijriMonth month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final first = monthLabel(month.start);
    final last = monthLabel(month.dateOf(month.length));

    return Row(
      children: [
        IconButton(
          tooltip: 'Bulan sebelumnya',
          icon: const Icon(AppIcons.caretLeft),
          color: AppColors.forestGreen,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                month.label,
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(
                  fontSize: 18,
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                first == last ? first : '$first – $last',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Bulan berikutnya',
          icon: const Icon(AppIcons.caretRight),
          color: AppColors.forestGreen,
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Tanggal hijriah besar, tanggal masehi kecil. Pekan dimulai hari Ahad.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.events,
    required this.today,
    required this.onTap,
  });

  static const _days = ['Ahd', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

  /// Tinggi baris terkecil yang masih memuat isinya.
  static const _minRow = 60.0;

  /// Di layar tinggi barisnya merenggang, kotaknya tidak ikut memanjang.
  static const _maxCell = 82.0;

  final HijriMonth month;
  final Map<int, List<HijriEvent>> events;
  final int? today;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final lead = month.start.weekday % 7;
    final rows = ((lead + month.length) / 7).ceil();

    // Tujuh kolom tidak memberi tempat untuk huruf yang sangat besar.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final day in _days)
                  Expanded(
                    child: Text(
                      day,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final height = (constraints.maxHeight / rows).clamp(
                  _minRow,
                  double.infinity,
                );
                // Hanya bergulir di layar yang terlalu pendek.
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      for (var row = 0; row < rows; row++)
                        SizedBox(
                          height: height,
                          child: Row(
                            children: [
                              for (var column = 1; column <= 7; column++)
                                Expanded(
                                  child: SizedBox(
                                    height: math.min(height, _maxCell),
                                    child: _cell(row * 7 + column - lead),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(int day) {
    if (day < 1 || day > month.length) return const SizedBox();
    return _DayCell(
      day: day,
      date: month.dateOf(day),
      events: events[day]!,
      isToday: day == today,
      onTap: () => onTap(day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.date,
    required this.events,
    required this.isToday,
    required this.onTap,
  });

  final int day;
  final DateTime date;
  final List<HijriEvent> events;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mark = events.isEmpty ? null : _colorOf(events.first.kind);
    // Puasa pekanan cukup bertitik, agar tanggal khusus tetap menonjol.
    final highlighted = events.any((event) => event.days.isNotEmpty);

    return Semantics(
      button: true,
      label: [
        '$day',
        dateLabel(date),
        if (isToday) 'hari ini',
        for (final event in events) event.title,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: isToday
              ? AppColors.forestGreen
              : highlighted
              ? mark?.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 21,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: isToday ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${date.day}',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    color: isToday ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isToday && mark != null ? AppColors.softGold : mark,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Penjelasan dari bawah layar, berisi puasa atau hari raya dan hadisnya.
void _showNotes(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<HijriEvent> events,
  String? footer,
}) {
  final text = Theme.of(context).textTheme;

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: text.titleLarge),
            const SizedBox(height: 2),
            Text(subtitle, style: text.bodySmall),
            for (final event in events) ...[
              const Divider(height: 28),
              Text(
                event.title,
                style: text.titleMedium?.copyWith(color: _colorOf(event.kind)),
              ),
              const SizedBox(height: 4),
              Text(
                [?event.when, event.note].join('. '),
                style: text.bodyMedium,
              ),
              for (final hadith in event.hadiths) HadithSource(hadith),
            ],
            if (footer != null) ...[
              const Divider(height: 28),
              Text(footer, style: text.bodySmall?.copyWith(height: 1.5)),
            ],
          ],
        ),
      ),
    ),
  );
}
