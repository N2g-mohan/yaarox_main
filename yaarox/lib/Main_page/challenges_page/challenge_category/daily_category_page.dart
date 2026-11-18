import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class DailyCategoryPage extends StatelessWidget {
  const DailyCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'daily',
    );
  }
}
