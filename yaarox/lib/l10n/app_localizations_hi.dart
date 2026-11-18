// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'YaaroX';

  @override
  String get home => 'होम';

  @override
  String get explore => 'एक्सप्लोर';

  @override
  String get profile => 'प्रोफ़ाइल';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get language => 'भाषा';

  @override
  String get login => 'लॉगिन';

  @override
  String get welcomeBack => 'वापसी पर स्वागत है';

  @override
  String get signInToContinue =>
      'अपनी यात्रा जारी रखने और अपने समुदाय से फिर से जुड़ने के लिए साइन इन करें।';

  @override
  String get usernameEmailPhone => 'यूज़रनेम / ईमेल / फ़ोन';

  @override
  String get password => 'पासवर्ड';

  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';

  @override
  String get iAmNotRobot => 'मैं रोबोट नहीं हूँ';

  @override
  String get skipForNow => 'अभी छोड़ें';

  @override
  String get orContinueWith => 'या इसके साथ जारी रखें';

  @override
  String get google => 'Google';

  @override
  String get zoho => 'Zoho';

  @override
  String get dontHaveAccount => 'क्या आपका अकाउंट नहीं है?';

  @override
  String get registerNow => 'अभी रजिस्टर करें';

  @override
  String get ok => 'ठीक है';

  @override
  String get zohoSignIn => 'Zoho से साइन इन';

  @override
  String get zohoOptionReadyMessage =>
      'Zoho विकल्प अभी UI में उपलब्ध है। वास्तविक Zoho लॉगिन के लिए Zoho OAuth Client ID, redirect URI और backend token verification की आवश्यकता होगी।';

  @override
  String get error => 'त्रुटि';

  @override
  String get internetConnectionNotAvailable =>
      'इंटरनेट कनेक्शन उपलब्ध नहीं है।';

  @override
  String get wrongUsernameOrPassword => 'यूज़रनेम या पासवर्ड गलत है।';

  @override
  String get loginFailed => 'लॉगिन विफल';

  @override
  String get captchaRequired => 'Captcha आवश्यक है';

  @override
  String get pleaseConfirmNotRobot => 'कृपया पुष्टि करें कि आप रोबोट नहीं हैं।';

  @override
  String get missingFields => 'जानकारी अधूरी है';

  @override
  String get pleaseFillUsernamePassword =>
      'कृपया यूज़रनेम और पासवर्ड दोनों भरें।';
}

/// The translations for Hindi, using the Latin script (`hi_Latn`).
class AppLocalizationsHiLatn extends AppLocalizationsHi {
  AppLocalizationsHiLatn() : super('hi_Latn');

  @override
  String get appName => 'YaaroX';

  @override
  String get home => 'Home';

  @override
  String get explore => 'Explore';

  @override
  String get profile => 'Profile';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get login => 'Login';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get signInToContinue =>
      'Apni journey continue karne aur apni community se dobara connect karne ke liye sign in karein.';

  @override
  String get usernameEmailPhone => 'Username / Email / Phone';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Password bhool gaye?';

  @override
  String get iAmNotRobot => 'Main robot nahi hoon';

  @override
  String get skipForNow => 'Abhi skip karein';

  @override
  String get orContinueWith => 'ya iske saath continue karein';

  @override
  String get google => 'Google';

  @override
  String get zoho => 'Zoho';

  @override
  String get dontHaveAccount => 'Account nahi hai?';

  @override
  String get registerNow => 'Abhi register karein';

  @override
  String get ok => 'OK';

  @override
  String get zohoSignIn => 'Zoho Sign-In';

  @override
  String get zohoOptionReadyMessage =>
      'Zoho option abhi UI mein ready hai. Real Zoho login ke liye Zoho OAuth Client ID, redirect URI aur backend token verification ki zarurat hogi.';

  @override
  String get error => 'Error';

  @override
  String get internetConnectionNotAvailable =>
      'Internet connection available nahi hai.';

  @override
  String get wrongUsernameOrPassword => 'Username ya password galat hai.';

  @override
  String get loginFailed => 'Login Failed';

  @override
  String get captchaRequired => 'Captcha Required';

  @override
  String get pleaseConfirmNotRobot =>
      'Please confirm karein ki aap robot nahi hain.';

  @override
  String get missingFields => 'Fields missing hain';

  @override
  String get pleaseFillUsernamePassword =>
      'Please Username aur Password dono fill karein.';
}
