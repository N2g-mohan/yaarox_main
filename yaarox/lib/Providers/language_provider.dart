import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  static const String _languageKey = 'app_language';

  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  Future<void> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();

    final savedLanguage = prefs.getString(_languageKey);

    switch (savedLanguage) {
      case 'hi':
        _locale = const Locale('hi');
        break;

      case 'hi_Latn':
        _locale = const Locale.fromSubtags(
          languageCode: 'hi',
          scriptCode: 'Latn',
        );
        break;

      case 'en':
      default:
        _locale = const Locale('en');
        break;
    }

    notifyListeners();
  }

  Future<void> changeLanguage(String languageCode) async {
    Locale newLocale;

    switch (languageCode) {
      case 'hi':
        newLocale = const Locale('hi');
        break;

      case 'hi_Latn':
        newLocale = const Locale.fromSubtags(
          languageCode: 'hi',
          scriptCode: 'Latn',
        );
        break;

      case 'en':
      default:
        newLocale = const Locale('en');
        languageCode = 'en';
        break;
    }

    // Same language already selected
    if (_locale.toLanguageTag() == newLocale.toLanguageTag()) {
      return;
    }

    _locale = newLocale;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_languageKey, languageCode);

    notifyListeners();
  }
}
