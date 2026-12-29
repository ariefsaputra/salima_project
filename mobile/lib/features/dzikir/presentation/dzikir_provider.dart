import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dzikir.dart';

final dzikirCollectionsProvider = FutureProvider<List<DzikirCollection>>((
  ref,
) async {
  final json = await rootBundle.loadString('assets/data/dzikir.json');
  return DzikirCollection.listFromJson(
    jsonDecode(json) as Map<String, dynamic>,
  );
});

class Tasbih {
  const Tasbih({this.count = 0, this.target = 33});

  final int count;

  /// 0 berarti menghitung tanpa batas.
  final int target;

  int get rounds => target == 0 ? 0 : count ~/ target;

  /// Hitungan di putaran ini. Putaran yang baru penuh tetap tampil penuh.
  int get inRound {
    if (target == 0 || count == 0) return count;
    return (count - 1) % target + 1;
  }

  bool get roundComplete => target != 0 && count != 0 && count % target == 0;
}

final tasbihProvider = AsyncNotifierProvider<TasbihNotifier, Tasbih>(
  TasbihNotifier.new,
);

/// Hitungan disimpan di HP, agar tidak hilang saat aplikasi tertutup.
class TasbihNotifier extends AsyncNotifier<Tasbih> {
  static const _countKey = 'tasbih_count';
  static const _targetKey = 'tasbih_target';

  @override
  Future<Tasbih> build() async {
    final prefs = await SharedPreferences.getInstance();
    return Tasbih(
      count: prefs.getInt(_countKey) ?? 0,
      target: prefs.getInt(_targetKey) ?? 33,
    );
  }

  Future<void> add() => _save((now) => (now.count + 1, now.target));

  Future<void> reset() => _save((now) => (0, now.target));

  /// Hitungan dimulai lagi, karena putaran lama memakai jumlah lain.
  Future<void> setTarget(int target) => _save((_) => (0, target));

  Future<void> _save((int, int) Function(Tasbih now) change) async {
    final now = state.value;
    if (now == null) return;

    final (count, target) = change(now);
    state = AsyncData(Tasbih(count: count, target: target));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_countKey, count);
    await prefs.setInt(_targetKey, target);
  }
}
