import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/theme/app_icons.dart';
import 'package:salima/core/widgets/duotone_icon.dart';

void main() {
  testWidgets('ikon dua warna tetap di tengah wadah yang lebih besar', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Center(
        child: SizedBox.square(
          dimension: 42,
          child: DuotoneIcon(AppIcons.kaaba, size: 24),
        ),
      ),
    );

    final layers = find.byType(RichText);
    expect(layers, findsNWidgets(2));
    for (final layer in layers.evaluate()) {
      final rect = tester.getRect(find.byWidget(layer.widget));
      expect(rect.size, const Size.square(24));
      expect(rect.center, tester.getCenter(find.byType(DuotoneIcon)));
    }
  });
}
