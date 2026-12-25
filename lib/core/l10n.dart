import 'package:flutter/widgets.dart';

extension L10n on BuildContext {
  bool get korean => Localizations.localeOf(this).languageCode == 'ko';

  /// Picks the English or Korean text for the current locale.
  String tr(String en, String ko) => korean ? ko : en;
}
