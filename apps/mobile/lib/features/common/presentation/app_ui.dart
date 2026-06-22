import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AppMenuSvgIcon extends StatelessWidget {
  const AppMenuSvgIcon(
    this.assetName, {
    super.key,
    this.enabled = true,
    this.size = 22,
  });

  final String assetName;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.42,
      child: SvgPicture.asset(
        'assets/menu/$assetName.svg',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}
