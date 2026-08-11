class PostModel {
  final String? id;
  final String username;
  final String profilePicUrl;
  final String date;
  final String caption;
  final String mediaType; // "image" or "reel"
  final String mediaUrl;
  final int likeCount;
  final int dislikeCount;
  final int commentCount;
  final bool isLiked;
  final bool isDisliked;
  final bool isSaved;
  final bool isFollowed;
  final bool? isNotInterested;

  PostModel({
    this.id,
    required this.username,
    required this.profilePicUrl,
    required this.date,
    required this.caption,
    required this.mediaType,
    required this.mediaUrl,
    required this.likeCount,
    required this.dislikeCount,
    required this.commentCount,
    required this.isLiked,
    required this.isDisliked,
    required this.isSaved,
    required this.isFollowed,
    this.isNotInterested,
  });
}
