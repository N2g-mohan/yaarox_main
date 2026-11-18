// ignore_for_file: constant_identifier_names

const int FEED_PAGE_SIZE = 20;
const int POST_PAGE_SIZE = 4;
const int FEED_MAX_PAGE_SIZE = 50;
const int FEED_CACHE_TTL_MINUTES = 15;
const int REEL_METADATA_CACHE_TTL_MINUTES = 15;
const int FEED_CACHE_MAX_ITEMS = 20;
const int FEED_LOAD_MORE_THRESHOLD_PERCENT = 75;
const int MAX_ACTIVE_REEL_CONTROLLERS = 3;
const int REEL_PRELOAD_COUNT = 1;

const double FEED_LOAD_MORE_THRESHOLD = FEED_LOAD_MORE_THRESHOLD_PERCENT / 100;

bool feedScrollThresholdReached(double pixels, double maxScrollExtent) {
  return maxScrollExtent > 0 &&
      pixels >= maxScrollExtent * FEED_LOAD_MORE_THRESHOLD;
}

bool feedIndexThresholdReached(int index, int itemCount) {
  if (itemCount <= 0) return false;
  final thresholdIndex = (itemCount * FEED_LOAD_MORE_THRESHOLD).ceil() - 1;
  return index >= thresholdIndex;
}
