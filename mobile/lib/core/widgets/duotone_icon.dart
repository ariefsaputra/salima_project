import 'package:flutter/widgets.dart';

import '../theme/app_colors.dart';

/// Ikon garis dari `AppIcons` dengan aksen berwarna lain.
///
/// Kedua lapisan digambar sebagai teks dari font terpisah yang memakai kode
/// ikon yang sama. `IconData` tidak bisa dipakai di sini karena build rilis
/// mewajibkannya konstan.
class DuotoneIcon extends StatelessWidget {
  const DuotoneIcon(
    this.icon, {
    super.key,
    required this.size,
    this.color = AppColors.forestGreen,
    this.accent = AppColors.warning,
  });

  final IconData icon;
  final double size;
  final Color color;
  final Color accent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    // Seperti Icon, tetap di tengah saat wadahnya memaksa ukuran lebih besar.
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.topLeft,
          children: [
            _layer('SalimaIconsMain', color),
            _layer('SalimaIconsAccent', accent),
          ],
        ),
      ),
    ),
  );

  Widget _layer(String family, Color color) => RichText(
    textDirection: TextDirection.ltr,
    overflow: TextOverflow.visible,
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        inherit: false,
        fontFamily: family,
        fontSize: size,
        height: 1,
        leadingDistribution: TextLeadingDistribution.even,
        color: color,
      ),
    ),
  );
}
