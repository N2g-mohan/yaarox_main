import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class SocialCategoryPage extends StatelessWidget {
  const SocialCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'social',
    );
  }
}
