import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class UnreadMessageIndicator extends StatelessWidget {
  final bool isVisible;
  final double size;
  final Color borderColor;

  const UnreadMessageIndicator({
    super.key,
    required this.isVisible,
    this.size = 9,
    this.borderColor = Colors.transparent,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.unreadMessageAccentRed,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1.5),
      ),
    );
  }
}
