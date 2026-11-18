import 'package:flutter/material.dart';

class MainBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const MainBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _surface = Color(0xFF12141E);
  static const _border = Color(0xFF252836);
  static const _purple = Color(0xFF7557F6);
  static const _purpleLight = Color(0xFFA58DFF);
  static const _text = Color(0xFFF5F6FA);
  static const _muted = Color(0xFF747A88);
  static const _pink = Color(0xFFF05AB9);

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.movie_outlined, Icons.movie_rounded, 'Reels'),
    (Icons.add_rounded, Icons.add_rounded, 'Upload'),
    (Icons.group_outlined, Icons.group_rounded, 'Friends'),
    (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Message'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.40),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: List.generate(_items.length, (index) {
            if (index == 2) return Expanded(child: _buildUploadButton());

            final item = _items[index];
            final selected = index == currentIndex;
            return Expanded(
              child: GestureDetector(
                onTap: () => onTap(index),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: selected ? 38 : 31,
                      height: 31,
                      decoration: BoxDecoration(
                        color: selected
                            ? _purple.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        selected ? item.$2 : item.$1,
                        size: selected ? 21 : 20,
                        color: selected ? _purpleLight : _muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$3,
                      style: TextStyle(
                        color: selected ? _text : _muted,
                        fontSize: 9.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildUploadButton() {
    return GestureDetector(
      onTap: () => onTap(2),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 64,
        child: Center(
          child: Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_purple, _pink],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              boxShadow: [
                BoxShadow(
                  color: _purple.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 27),
          ),
        ),
      ),
    );
  }
}
