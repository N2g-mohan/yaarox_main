import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class AnimatedSkeleton extends StatefulWidget {
  final Widget child;

  const AnimatedSkeleton({super.key, required this.child});

  @override
  State<AnimatedSkeleton> createState() => _AnimatedSkeletonState();
}

class _AnimatedSkeletonState extends State<AnimatedSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final shift = bounds.width * 2.6 * _controller.value;
            return LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.035),
                Colors.white.withValues(alpha: 0.16),
                Colors.white.withValues(alpha: 0.035),
              ],
              stops: const [0.0, 0.5, 1.0],
              transform: _SkeletonGradientTransform(shift),
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final Color color;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
    this.color = AppColors.skeletonAccentDarkBlue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _SkeletonGradientTransform extends GradientTransform {
  final double shift;

  const _SkeletonGradientTransform(this.shift);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(shift - bounds.width * 1.3, 0, 0);
  }
}
