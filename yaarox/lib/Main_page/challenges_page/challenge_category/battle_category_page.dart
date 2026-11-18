import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class BattleCategoryPage extends StatelessWidget {
  const BattleCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'battle',
    );
  }
}
