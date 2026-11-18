import 'package:flutter/material.dart';

Route<T> buildMainTabRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 360),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final slideAnimation = Tween<Offset>(
        begin: const Offset(0.18, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation);

      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: SlideTransition(position: slideAnimation, child: child),
      );
    },
  );
}

void goToMainHome(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
}

void replaceWithMainTab(BuildContext context, Widget page) {
  Navigator.of(
    context,
  ).pushAndRemoveUntil(buildMainTabRoute(page), (route) => route.isFirst);
}
