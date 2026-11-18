import 'package:flutter_test/flutter_test.dart';

import 'package:yaarox_app/Api_services/feed_config.dart';

void main() {
  test('Posts trigger only at the configured 75 percent threshold', () {
    expect(FEED_LOAD_MORE_THRESHOLD_PERCENT, 75);
    expect(feedScrollThresholdReached(74, 100), isFalse);
    expect(feedScrollThresholdReached(75, 100), isTrue);
  });

  test('Reels trigger at the configured 75 percent item threshold', () {
    expect(feedIndexThresholdReached(13, 20), isFalse);
    expect(feedIndexThresholdReached(14, 20), isTrue);
    expect(feedIndexThresholdReached(0, 0), isFalse);
  });

  test('feed request limits remain unchanged', () {
    expect(FEED_PAGE_SIZE, 20);
    expect(FEED_MAX_PAGE_SIZE, 50);
  });
}
