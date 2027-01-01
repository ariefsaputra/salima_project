import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../dzikir/presentation/widgets/hadith_source.dart';
import 'hijri_calendar.dart';

/// Warna tanda di kalender, keterangannya, dan daftar di bawahnya.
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
    return Scaffold(
      appBar: AppBar(title: const Text('Kalender Hijriah')),
      body: ref
          .watch(hijriCalendarProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) =>
                const Center(child: Text('Kalender tidak dapat dibuka.')),
            data: (calendar) =>
                _Calendar(calendar: calendar, today: today ?? DateTime.now()),
          ),
    );
  }
}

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
  late int? _selected = _month.dayOf(widget.today);

  HijriMonth get _month => widget.calendar.months[_index];

  void _open(int index) {
    if (index < 0 || index >= widget.calendar.months.length) return;
    setState(() {
      _index = index;
      _selected = _month.dayOf(widget.today);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final month = _month;
    final events = widget.calendar.eventsIn(month);
    final marked = {
      for (var day = 1; day <= month.length; day++)
        day: widget.calendar.eventsOn(month, day),
    };
    final awaitsIsbat =
        month.decidedByIsbat && month.start.isAfter(widget.today);

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                final speed = details.primaryVelocity ?? 0;
                if (speed.abs() > 200) _open(_index + (speed < 0 ? 1 : -1));
              },
              // Daerah kosong di kalender juga dapat digeser.
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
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
                          style: text.bodySmall?.copyWith(
                            color: const Color(0xFF7A5A16),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    _MonthGrid(
                      month: month,
                      marked: marked,
                      today: month.dayOf(widget.today),
                      selected: _selected,
                      onSelected: (day) => setState(() => _selected = day),
                    ),
                    if (_selected case final day?) ...[
                      const Divider(height: 24),
                      _SelectedDay(
                        month: month,
                        day: day,
                        events: marked[day]!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_current case final current? when current != _index)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: TextButton.icon(
                  onPressed: () => _open(current),
                  icon: const Icon(AppIcons.calendarDots),
                  label: const Text('Kembali ke hari ini'),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text('Puasa dan hari raya bulan ini', style: text.titleMedium),
          const SizedBox(height: 10),
          for (final event in events)
            _EventCard(
              // Kartu yang terbuka tidak terbawa ke bulan lain.
              key: ValueKey((_index, event.title)),
              event: event,
              month: month,
              days: widget.calendar.daysOf(event, month),
            ),
          const SizedBox(height: 10),
          Text(
            'Dihitung dengan kriteria Kementerian Agama (MABIMS). Awal Ramadan, '
            'Syawal, dan Zulhijah ditetapkan lewat sidang isbat, sehingga '
            'dapat berbeda sehari. Tanggal hijriah berganti saat Magrib; '
            'di sini ditulis menurut siang harinya.',
            style: text.bodySmall?.copyWith(height: 1.5),
          ),
        ],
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
    required this.marked,
    required this.today,
    required this.selected,
    required this.onSelected,
  });

  static const _days = ['Ahd', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

  final HijriMonth month;
  final Map<int, List<HijriEvent>> marked;
  final int? today;
  final int? selected;
  final ValueChanged<int> onSelected;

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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var column = 1; column <= 7; column++)
                  Expanded(child: _cell(row * 7 + column - lead)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(int day) {
    if (day < 1 || day > month.length) return const SizedBox(height: 54);
    return _DayCell(
      day: day,
      date: month.dateOf(day),
      events: marked[day]!,
      isToday: day == today,
      isSelected: day == selected,
      onTap: () => onSelected(day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.date,
    required this.events,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final int day;
  final DateTime date;
  final List<HijriEvent> events;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mark = events.isEmpty ? null : _colorOf(events.first.kind);
    // Puasa pekanan cukup bertitik, agar tanggal khusus tetap menonjol.
    final highlighted = events.any((event) => event.days.isNotEmpty);

    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        '$day',
        dateLabel(date),
        if (isToday) 'hari ini',
        for (final event in events) event.title,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          height: 54,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: isToday
                ? AppColors.forestGreen
                : highlighted
                ? mark?.withValues(alpha: 0.14)
                : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: isSelected
                ? Border.all(
                    color: isToday ? AppColors.softGold : AppColors.forestGreen,
                    width: 1.5,
                  )
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: AppTypography.headingFont,
                  fontSize: 16,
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
                  fontSize: 10,
                  height: 1.2,
                  color: isToday ? Colors.white : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: isToday && mark != null ? AppColors.softGold : mark,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedDay extends StatelessWidget {
  const _SelectedDay({
    required this.month,
    required this.day,
    required this.events,
  });

  final HijriMonth month;
  final int day;
  final List<HijriEvent> events;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final date = month.dateOf(day);

    return Column(
      children: [
        Text(
          '$day ${month.label}',
          textAlign: TextAlign.center,
          style: text.labelLarge,
        ),
        const SizedBox(height: 2),
        Text(
          '${dayName(date)}, ${dateLabel(date)}',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        for (final event in events) ...[
          const SizedBox(height: 4),
          Text(
            event.title,
            textAlign: TextAlign.center,
            style: text.labelLarge?.copyWith(color: _colorOf(event.kind)),
          ),
        ],
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    super.key,
    required this.event,
    required this.month,
    required this.days,
  });

  final HijriEvent event;
  final HijriMonth month;

  /// Tanggalnya di bulan ini, tanpa hari yang dilarang berpuasa.
  final List<int> days;

  /// Contoh: "9 Zulhijah 1448 H · Ahad, 16 Mei 2027".
  String get _time {
    if (event.when case final time?) return time;
    final first = month.dateOf(days.first);
    if (days.length == 1) {
      return '${days.single} ${month.label} · '
          '${dayName(first)}, ${dateLabel(first)}';
    }
    return '${days.first}–${days.last} ${month.label} · '
        '${dateLabel(first)} – ${dateLabel(month.dateOf(days.last))}';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _colorOf(event.kind),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    event.title,
                    style: text.titleMedium?.copyWith(fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(_time, style: text.bodySmall),
            const SizedBox(height: 4),
            Text(event.note, style: text.bodyMedium),
            const SizedBox(height: 8),
            for (final hadith in event.hadiths) ...[
              const Divider(height: 1),
              HadithSource(hadith),
            ],
          ],
        ),
      ),
    );
  }
}
