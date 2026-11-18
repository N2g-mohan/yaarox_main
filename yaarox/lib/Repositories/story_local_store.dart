import 'package:shared_preferences/shared_preferences.dart';

class StoryLocalStore {
  static const int maxStories = 5;
  static const String _key = 'friends_own_story_images';

  static Future<List<String>> read() async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_key) ?? const <String>[])
        .take(maxStories)
        .toList();
  }

  static Future<List<String>> add(String path) async {
    final stories = await read();
    if (stories.length >= maxStories) return stories;

    final next = [...stories, path];
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_key, next);
    return next;
  }

  static Future<void> save(List<String> paths) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_key, paths.take(maxStories).toList());
  }
}
