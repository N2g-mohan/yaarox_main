import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/Api_services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'token': 'abc123',
      'refreshToken': 'refresh456',
      'userId': 'user-42',
      'session': 'session-1',
      'auth': 'auth-cookie',
      'accessToken': 'acc-789',
    });
  });

  test(
    'logout clears auth/session values and marks session unauthenticated',
    () async {
      final authService = AuthService();

      final result = await authService.logout();
      final prefs = await SharedPreferences.getInstance();

      expect(result.success, isTrue);
      expect(prefs.getString('token'), isNull);
      expect(prefs.getString('refreshToken'), isNull);
      expect(prefs.getString('userId'), isNull);
      expect(prefs.getString('accessToken'), isNull);
      expect(prefs.getString('session'), isNull);
      expect(prefs.getString('auth'), isNull);
    },
  );
}
