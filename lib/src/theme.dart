import 'package:material_ui/material_ui.dart';

/// Colours the list can't take from your [ColorScheme].
///
/// Add it to `ThemeData.extensions`. Anything left null gets a default that
/// suits the theme's brightness.
@immutable
class TransactionListTheme extends ThemeExtension<TransactionListTheme> {
  const TransactionListTheme({
    this.incomingColor,
    this.outgoingColor,
    this.pendingColor,
    this.failedColor,
    this.headerColor,
  });

  final Color? incomingColor;
  final Color? outgoingColor;
  final Color? pendingColor;
  final Color? failedColor;

  /// Behind the day headers. Keep it opaque, since rows scroll under it.
  final Color? headerColor;

  /// The theme in [context], with every colour filled in.
  static TransactionListTheme of(BuildContext context) {
    final theme = Theme.of(context);
    final own = theme.extension<TransactionListTheme>();
    final dark = theme.brightness == Brightness.dark;
    return TransactionListTheme(
      incomingColor:
          own?.incomingColor ??
          (dark ? const Color(0xFF6FD69B) : const Color(0xFF137A43)),
      outgoingColor: own?.outgoingColor ?? theme.colorScheme.onSurface,
      pendingColor:
          own?.pendingColor ??
          (dark ? const Color(0xFFF2BE5C) : const Color(0xFF8A5A00)),
      failedColor: own?.failedColor ?? theme.colorScheme.error,
      headerColor: own?.headerColor ?? theme.scaffoldBackgroundColor,
    );
  }

  @override
  TransactionListTheme copyWith({
    Color? incomingColor,
    Color? outgoingColor,
    Color? pendingColor,
    Color? failedColor,
    Color? headerColor,
  }) => TransactionListTheme(
    incomingColor: incomingColor ?? this.incomingColor,
    outgoingColor: outgoingColor ?? this.outgoingColor,
    pendingColor: pendingColor ?? this.pendingColor,
    failedColor: failedColor ?? this.failedColor,
    headerColor: headerColor ?? this.headerColor,
  );

  @override
  TransactionListTheme lerp(TransactionListTheme? other, double t) =>
      TransactionListTheme(
        incomingColor: Color.lerp(incomingColor, other?.incomingColor, t),
        outgoingColor: Color.lerp(outgoingColor, other?.outgoingColor, t),
        pendingColor: Color.lerp(pendingColor, other?.pendingColor, t),
        failedColor: Color.lerp(failedColor, other?.failedColor, t),
        headerColor: Color.lerp(headerColor, other?.headerColor, t),
      );
}
