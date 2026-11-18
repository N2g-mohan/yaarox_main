import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class TeamCategoryPage extends StatelessWidget {
  const TeamCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'team',
    );
  }
}
