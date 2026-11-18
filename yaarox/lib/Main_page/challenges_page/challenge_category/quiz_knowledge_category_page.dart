import 'package:flutter/material.dart';
import 'challenge_category_detail_screen.dart';

class QuizKnowledgeCategoryPage extends StatelessWidget {
  const QuizKnowledgeCategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChallengeCategoryDetailScreen(
      categoryId: 'quiz_knowledge',
    );
  }
}
