import 'package:flutter/material.dart';

class AvatarPalette {
  const AvatarPalette(this.background, this.foreground);
  final Color background;
  final Color foreground;
}

class AppStatusColors extends ThemeExtension<AppStatusColors> {
  const AppStatusColors({
    required this.pending,
    required this.pendingContainer,
    required this.onPendingContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.offlineBanner,
    required this.onOfflineBanner,
  });

  final Color pending;
  final Color pendingContainer;
  final Color onPendingContainer;
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color offlineBanner;
  final Color onOfflineBanner;

  static const List<AvatarPalette> avatarPalettes = [
    AvatarPalette(Color(0xFFE0E7FF), Color(0xFF312E81)),
    AvatarPalette(Color(0xFFCCFBF1), Color(0xFF134E4A)),
    AvatarPalette(Color(0xFFFFE4E6), Color(0xFF881337)),
    AvatarPalette(Color(0xFFFEF3C7), Color(0xFF78350F)),
    AvatarPalette(Color(0xFFEDE9FE), Color(0xFF4C1D95)),
    AvatarPalette(Color(0xFFE0F2FE), Color(0xFF0C4A6E)),
  ];

  @override
  AppStatusColors copyWith({
    Color? pending,
    Color? pendingContainer,
    Color? onPendingContainer,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? offlineBanner,
    Color? onOfflineBanner,
  }) {
    return AppStatusColors(
      pending: pending ?? this.pending,
      pendingContainer: pendingContainer ?? this.pendingContainer,
      onPendingContainer: onPendingContainer ?? this.onPendingContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      offlineBanner: offlineBanner ?? this.offlineBanner,
      onOfflineBanner: onOfflineBanner ?? this.onOfflineBanner,
    );
  }

  @override
  AppStatusColors lerp(ThemeExtension<AppStatusColors>? other, double t) {
    if (other is! AppStatusColors) return this;
    return AppStatusColors(
      pending: Color.lerp(pending, other.pending, t)!,
      pendingContainer:
          Color.lerp(pendingContainer, other.pendingContainer, t)!,
      onPendingContainer:
          Color.lerp(onPendingContainer, other.onPendingContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      offlineBanner: Color.lerp(offlineBanner, other.offlineBanner, t)!,
      onOfflineBanner:
          Color.lerp(onOfflineBanner, other.onOfflineBanner, t)!,
    );
  }
}

class AppTheme {
  const AppTheme._();

  static const _seedColor = Color(0xFF3F51B5);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
      primary: const Color(0xFF24389C),
      primaryContainer: const Color(0xFF3F51B5),
      onPrimaryContainer: Colors.white,
      error: const Color(0xFFBA1A1A),
      errorContainer: const Color(0xFFFFDAD6),
      onErrorContainer: const Color(0xFF410002),
      surface: const Color(0xFFFBF8FF),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF4F2FC),
      surfaceContainer: const Color(0xFFEFEDF6),
      surfaceContainerHigh: const Color(0xFFE9E7F0),
      outlineVariant: const Color(0xFFC5C5D4),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF4F2FC),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFFBF8FF),
        foregroundColor: Color(0xFF1A1B22),
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFC5C5D4), width: 0.75),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFC5C5D4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFC5C5D4)),
        ),
      ),
      extensions: const [
        AppStatusColors(
          pending: Color(0xFFB45309),
          pendingContainer: Color(0xFFFEF3C7),
          onPendingContainer: Color(0xFF78350F),
          success: Color(0xFF15803D),
          successContainer: Color(0xFFDCFCE7),
          onSuccessContainer: Color(0xFF14532D),
          offlineBanner: Color(0xFFE4E4E7),
          onOfflineBanner: Color(0xFF27272A),
        ),
      ],
    );
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
      primary: const Color(0xFFBAC3FF),
      onPrimary: const Color(0xFF08218A),
      primaryContainer: const Color(0xFF3F51B5),
      onPrimaryContainer: Colors.white,
      error: const Color(0xFFFFB4AB),
      errorContainer: const Color(0xFF93000A),
      onErrorContainer: const Color(0xFFFFDAD6),
      surface: const Color(0xFF121319),
      surfaceContainerLowest: const Color(0xFF0D0E14),
      surfaceContainerLow: const Color(0xFF1A1B22),
      surfaceContainer: const Color(0xFF1F1F26),
      surfaceContainerHigh: const Color(0xFF292930),
      outlineVariant: const Color(0xFF454652),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF121319),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF121319),
        foregroundColor: Color(0xFFE3E1EA),
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1A1B22),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF454652), width: 0.75),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1F1F26),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF454652)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF454652)),
        ),
      ),
      extensions: const [
        AppStatusColors(
          pending: Color(0xFFFBBF24),
          pendingContainer: Color(0xFF78350F),
          onPendingContainer: Color(0xFFFEF3C7),
          success: Color(0xFF4ADE80),
          successContainer: Color(0xFF14532D),
          onSuccessContainer: Color(0xFFDCFCE7),
          offlineBanner: Color(0xFF27272A),
          onOfflineBanner: Color(0xFFE4E4E7),
        ),
      ],
    );
  }
}

