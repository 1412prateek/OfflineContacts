import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.initials,
    required this.fullName,
    this.imageUrl,
    this.radius = 24,
  });

  final String initials;
  final String fullName;
  final String? imageUrl;
  final double radius;

  AvatarPalette _paletteFor(String seed) {
    final palettes = AppStatusColors.avatarPalettes;
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palettes[hash % palettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(fullName);
    final url = imageUrl?.trim();

    return Semantics(
      label: 'Avatar for $fullName',
      image: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: palette.background,
        foregroundColor: palette.foreground,
        child: url != null && url.isNotEmpty
            ? ClipOval(
                child: Image.network(
                  url,
                  width: radius * 2,
                  height: radius * 2,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _InitialsText(
                    initials: initials,
                    color: palette.foreground,
                    radius: radius,
                  ),
                ),
              )
            : _InitialsText(
                initials: initials,
                color: palette.foreground,
                radius: radius,
              ),
      ),
    );
  }
}

class _InitialsText extends StatelessWidget {
  const _InitialsText({
    required this.initials,
    required this.color,
    required this.radius,
  });

  final String initials;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Text(
      initials,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w600,
        fontSize: radius * 0.65,
      ),
    );
  }
}

