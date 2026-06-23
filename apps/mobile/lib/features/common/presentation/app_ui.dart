import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const appMenuIconSize = 22.0;
const appMenuRowHeight = 42.0;
const appBottomSheetRowHeight = 54.0;

class AppMenuSvgIcon extends StatelessWidget {
  const AppMenuSvgIcon(
    this.assetName, {
    super.key,
    this.enabled = true,
    this.size = appMenuIconSize,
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

class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class AppSheetActionRow extends StatelessWidget {
  const AppSheetActionRow({
    super.key,
    required this.icon,
    required this.label,
    this.enabled = true,
    this.onTap,
  });

  final Widget icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final opacity = enabled ? 1.0 : 0.42;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: opacity,
        child: SizedBox(
          height: appBottomSheetRowHeight,
          child: Row(
            children: [
              SizedBox(width: 32, child: Center(child: icon)),
              const SizedBox(width: 10),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}
