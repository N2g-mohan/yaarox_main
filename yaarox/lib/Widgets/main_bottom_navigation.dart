import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../Api_services/message_service.dart';
import 'unread_message_indicator.dart';

class MainBottomNavigation extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const MainBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<MainBottomNavigation> createState() => _MainBottomNavigationState();
}

class _MainBottomNavigationState extends State<MainBottomNavigation> {
  static const _surface = AppColors.homeLuxuryCard;
  static const _border = AppColors.homeLuxuryCardBorder;
  static const _purple = AppColors.homeLuxuryPurple;
  static const _purpleLight = AppColors.homeLuxuryPurpleLight;
  static const _text = AppColors.homeLuxuryTextPrimary;
  static const _muted = AppColors.navigationAccentBlue;
  static const _pink = AppColors.homeLuxuryPink;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.movie_outlined, Icons.movie_rounded, 'Reels'),
    (Icons.add_rounded, Icons.add_rounded, 'Upload'),
    (Icons.group_outlined, Icons.group_rounded, 'Friends'),
    (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Message'),
  ];

  @override
  void initState() {
    super.initState();
    final messageService = MessageService();
    unawaited(messageService.refreshUnreadMessageCount());
    messageService.startUnreadMessageEventStream();
  }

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
            final selected = index == widget.currentIndex;
            return Expanded(
              child: GestureDetector(
                onTap: () => widget.onTap(index),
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
                      child: index == 4
                          ? ValueListenableBuilder<int>(
                              valueListenable:
                                  MessageService.unreadMessageCount,
                              builder: (context, unreadCount, child) {
                                return Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.center,
                                  children: [
                                    Icon(
                                      selected ? item.$2 : item.$1,
                                      size: selected ? 21 : 20,
                                      color: selected ? _purpleLight : _muted,
                                    ),
                                    if (unreadCount > 0)
                                      Positioned(
                                        top: -3,
                                        right: -5,
                                        child: const UnreadMessageIndicator(
                                          isVisible: true,
                                          borderColor: _surface,
                                        ),
                                      ),
                                  ],
                                );
                              },
                            )
                          : Icon(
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
      onTap: () => widget.onTap(2),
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
