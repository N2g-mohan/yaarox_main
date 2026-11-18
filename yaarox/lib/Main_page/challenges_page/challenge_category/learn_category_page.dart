import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class LearnCategoryPage extends StatelessWidget {
  const LearnCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'learn',
    );
  }
}
