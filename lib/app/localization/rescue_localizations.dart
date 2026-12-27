import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

/// The texts of the app, and those of the widgets that it is built from.
const rescueLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  RescueLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

class RescueLocalizations {
  const RescueLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[Locale('en')];

  static const LocalizationsDelegate<RescueLocalizations> delegate =
      _RescueLocalizationsDelegate();

  static RescueLocalizations of(BuildContext context) {
    return Localizations.of<RescueLocalizations>(context, RescueLocalizations)!;
  }

  String get appName => 'RescueMesh';
  String get internetUnknown => 'Internet not checked';
  String get internetOffline => 'Internet offline';
  String get internetLimited => 'Internet limited';
  String get internetOnline => 'Internet online';
  String get meshSearching => 'Mesh searching';
  String get meshConnected => 'Mesh connected';
  String get meshUnavailable => 'Mesh unavailable';
  String get syncUnknown => 'Reports not checked';
  String get syncIdle => 'No reports waiting';
  String reportsWaiting(int count) =>
      count == 1 ? '1 report waiting' : '$count reports waiting';
  String get syncRunning => 'Sync running';
  String get syncBlocked => 'Reports cannot be saved';
  String get syncIncomplete => 'Reports may be missing';
  String get spaceLow => 'Phone almost full';
  String get readinessHint => 'check if this phone is ready';
  String get foundationStatusLabel => 'Network and sync status';
}

class _RescueLocalizationsDelegate
    extends LocalizationsDelegate<RescueLocalizations> {
  const _RescueLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return RescueLocalizations.supportedLocales.any(
      (supported) => supported.languageCode == locale.languageCode,
    );
  }

  @override
  Future<RescueLocalizations> load(Locale locale) async {
    return RescueLocalizations(locale);
  }

  @override
  bool shouldReload(_RescueLocalizationsDelegate old) => false;
}
