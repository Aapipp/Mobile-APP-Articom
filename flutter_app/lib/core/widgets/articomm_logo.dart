import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Official Articomm logo, rendered from the unmodified source SVG.
class ArticommLogo extends StatelessWidget {
  const ArticommLogo({super.key, this.size = 32});

  static const assetPath = 'assets/brand/articomm_logo.svg';

  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      semanticsLabel: 'Articomm',
    );
  }
}
