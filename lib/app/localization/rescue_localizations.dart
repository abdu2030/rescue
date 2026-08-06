import 'package:flutter/widgets.dart';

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
  String get internetOffline => 'Internet offline';
  String get internetLimited => 'Internet limited';
  String get internetOnline => 'Internet online';
  String get meshSearching => 'Mesh searching';
  String get meshConnected => 'Mesh connected';
  String get meshUnavailable => 'Mesh unavailable';
  String get syncIdle => 'Sync idle';
  String get syncQueued => 'Sync queued';
  String get syncRunning => 'Sync running';
  String get syncBlocked => 'Sync blocked';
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
