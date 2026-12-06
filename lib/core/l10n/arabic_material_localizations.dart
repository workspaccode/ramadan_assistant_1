import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';

/// Arabic Material strings with Arabic-Indic digits.
///
/// Flutter formats Material numbers (calendar days, picker hours and minutes)
/// with intl's plain `ar` number symbols, whose zero digit is the Latin `0`,
/// while its `ar` dates already use `٠-٩`. A month header of «ديسمبر ٢٠٢٦»
/// above days numbered 1-31 is the result. This delegate keeps every Material
/// string and date format of `ar` and swaps only the two number formats for
/// `ar_EG`, whose symbols use Arabic-Indic digits, as the rest of the app does.
class ArabicMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const ArabicMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';

  @override
  Future<MaterialLocalizations> load(Locale locale) async {
    // Loads intl's date symbols for every Material locale.
    await GlobalMaterialLocalizations.delegate.load(locale);
    const dates = 'ar';
    return SynchronousFuture<MaterialLocalizations>(
      getMaterialTranslation(
        locale,
        intl.DateFormat.y(dates),
        intl.DateFormat.yMd(dates),
        intl.DateFormat.yMMMd(dates),
        intl.DateFormat.MMMEd(dates),
        intl.DateFormat.yMMMMEEEEd(dates),
        intl.DateFormat.yMMMM(dates),
        intl.DateFormat.MMMd(dates),
        intl.NumberFormat('#,##0.###', 'ar_EG'),
        intl.NumberFormat('00', 'ar_EG'),
      )!,
    );
  }

  @override
  bool shouldReload(ArabicMaterialLocalizationsDelegate old) => false;
}

/// The app's delegates: the Arabic-digit Material strings first, so they win
/// over [GlobalMaterialLocalizations.delegate] for `ar`.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates =
    <LocalizationsDelegate<dynamic>>[
      ArabicMaterialLocalizationsDelegate(),
      ...AppLocalizations.localizationsDelegates,
    ];
