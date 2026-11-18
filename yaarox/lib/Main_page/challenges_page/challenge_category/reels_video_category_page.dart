import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class ReelsVideoCategoryPage extends StatelessWidget {
  const ReelsVideoCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'reels_video',
    );
  }
}
