import 'package:flutter_test/flutter_test.dart';
import 'package:yaarox_app/Main_page/service_page/post_detail_page.dart';

void main() {
  group('extractPostUserInfo', () {
    test('returns the string ID when userId is a plain string', () {
      final info = extractPostUserInfo('64abc123');

      expect(info.userId, '64abc123');
      expect(info.username, 'Unknown');
      expect(info.profilePicture, isNull);
    });

    test('returns username and profile picture when userId is a map', () {
      final info = extractPostUserInfo({
        '_id': '64abc123',
        'username': 'alice',
        'profilePicture': '/uploads/abc.jpg',
      });

      expect(info.userId, '64abc123');
      expect(info.username, 'alice');
      expect(info.profilePicture, '/uploads/abc.jpg');
    });
  });
}
