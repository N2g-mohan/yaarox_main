import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class TechCodingCategoryPage extends StatelessWidget {
  const TechCodingCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'tech_coding',
    );
  }
}
