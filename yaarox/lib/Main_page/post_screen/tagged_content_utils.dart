String? resolveMentionIdentifier(dynamic mention) {
  if (mention == null) {
    return null;
  }

  if (mention is String) {
    final initialValue = mention.trim();
    return initialValue.isEmpty ? null : initialValue;
  }

  if (mention is Map) {
    final candidate = mention['_id'] ?? mention['id'] ?? mention['userId'];
    if (candidate == null) {
      return null;
    }
    return candidate.toString();
  }

  return mention.toString();
}

bool containsMention(dynamic mentions, String userId) {
  if (userId.isEmpty) {
    return false;
  }

  if (mentions == null) {
    return false;
  }

  if (mentions is Iterable) {
    return mentions.any(
      (mention) => resolveMentionIdentifier(mention) == userId,
    );
  }

  return resolveMentionIdentifier(mentions) == userId;
}

bool containsMentionInAnyField(Map<String, dynamic> item, String userId) {
  final candidates = [
    item['mentions'],
    item['mentionedUsers'],
    item['taggedUsers'],
    item['taggedUserIds'],
    item['mentionUsers'],
  ];

  for (final candidate in candidates) {
    if (containsMention(candidate, userId)) {
      return true;
    }
  }

  return false;
}
