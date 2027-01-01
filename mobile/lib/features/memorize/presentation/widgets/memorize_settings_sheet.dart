import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/choice_pill.dart';
import '../../data/memorize_scope.dart';
import '../../data/memorize_settings.dart';
import '../memorize_settings_provider.dart';

Future<void> showMemorizeSettings(
  BuildContext context, {
  required List<MemorizeScope> scopes,
  required MemorizeScope selected,
  required ValueChanged<MemorizeScope> onScope,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: AppColors.warmIvory,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      _SettingsSheet(scopes: scopes, selected: selected, onScope: onScope),
);

class _SettingsSheet extends ConsumerStatefulWidget {
  const _SettingsSheet({
    required this.scopes,
    required this.selected,
    required this.onScope,
  });

  final List<MemorizeScope> scopes;
  final MemorizeScope selected;
  final ValueChanged<MemorizeScope> onScope;

  @override
  ConsumerState<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends ConsumerState<_SettingsSheet> {
  late MemorizeScope _scope = widget.selected;

  static String _label(MemorizeScope scope) {
    if (scope.isPage) return 'Satu halaman';
    if (!scope.isPortion) return 'Surah ${scope.surah!.nameLatin}';
    return scope.first == scope.last
        ? 'Ayat ${scope.first}'
        : 'Ayat ${scope.first} sampai ${scope.last}';
  }

  void _change(MemorizeSettings Function(MemorizeSettings) update) =>
      ref.read(memorizeSettingsProvider.notifier).change(update);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final settings =
        ref.watch(memorizeSettingsProvider).value ?? const MemorizeSettings();

    List<Widget> choices(String title, List<Widget> pills) => [
      const SizedBox(height: 16),
      Text(title, style: text.titleMedium?.copyWith(fontSize: 15)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: pills),
    ];

    Widget toggle(
      String title,
      String subtitle, {
      required bool value,
      required ValueChanged<bool> onChanged,
    }) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: text.titleMedium?.copyWith(fontSize: 15)),
      subtitle: Text(subtitle, style: text.bodySmall),
      value: value,
      onChanged: onChanged,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengaturan hafalan', style: text.titleLarge),
            ...choices('Yang dihafal', [
              for (final scope in widget.scopes)
                ChoicePill(
                  label: _label(scope),
                  isSelected: scope == _scope,
                  onTap: () {
                    setState(() => _scope = scope);
                    widget.onScope(scope);
                  },
                ),
            ]),
            ...choices('Petunjuk di awal ayat', [
              for (final count in MemorizeSettings.hintChoices)
                ChoicePill(
                  label: '$count kata',
                  isSelected: count == settings.hintWords,
                  onTap: () => _change((it) => it.copyWith(hintWords: count)),
                ),
            ]),
            ...choices('Ulang setiap ayat', [
              for (final count in MemorizeSettings.repeatChoices)
                ChoicePill(
                  label: MemorizeSettings.repeatLabel(count),
                  isSelected: count == settings.repeats,
                  onTap: () => _change((it) => it.copyWith(repeats: count)),
                ),
            ]),
            const SizedBox(height: 12),
            toggle(
              'Jeda untuk menirukan',
              'Qari berhenti sepanjang ayat yang baru dibaca',
              value: settings.pausesToEcho,
              onChanged: (value) =>
                  _change((it) => it.copyWith(pausesToEcho: value)),
            ),
            toggle(
              'Tampilkan terjemahan saat ayat dibuka',
              'Membantu mengingat lewat artinya',
              value: settings.showsTranslation,
              onChanged: (value) =>
                  _change((it) => it.copyWith(showsTranslation: value)),
            ),
          ],
        ),
      ),
    );
  }
}
