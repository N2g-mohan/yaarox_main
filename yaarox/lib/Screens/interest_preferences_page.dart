import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import '../Api_services/interest_service.dart';
import '../Models/interest_categories.dart';

class InterestPreferencesPage extends StatefulWidget {
  const InterestPreferencesPage({
    super.key,
    this.initialInterests = const [],
    this.isOnboarding = false,
  });

  final List<String> initialInterests;
  final bool isOnboarding;

  @override
  State<InterestPreferencesPage> createState() =>
      _InterestPreferencesPageState();
}

class _InterestPreferencesPageState extends State<InterestPreferencesPage> {
  static const background = AppColors.homeLuxuryBackground;
  static const surface = AppColors.homeLuxuryCard;
  static const gold = AppColors.homeLuxuryGold;
  static const purple = AppColors.luxuryPurple;
  static const primaryText = AppColors.homeLuxuryTextPrimary;
  static const secondaryText = AppColors.homeLuxuryTextSecondaryAlt;

  final InterestService _service = InterestService();
  late Set<String> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialInterests.isNotEmpty
        ? widget.initialInterests.toSet()
        : defaultInterestNames().toSet();
  }

  Future<void> _save({bool useRandom = false}) async {
    if (_saving) return;
    final interests = useRandom ? defaultInterestNames() : _selected.toList();
    setState(() => _saving = true);
    final response = await _service.savePreferences(interests);
    if (!mounted) return;
    setState(() => _saving = false);
    if (response.success) {
      Navigator.pop(context, response.data);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.error ?? 'Unable to save preferences'),
          backgroundColor: surface,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 8),
              child: Row(
                children: [
                  if (!widget.isOnboarding)
                    IconButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: primaryText,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      widget.isOnboarding
                          ? 'Make YaaroX yours'
                          : 'Your interests',
                      style: const TextStyle(
                        color: primaryText,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (!widget.isOnboarding)
                    IconButton(
                      tooltip: 'Reset interests',
                      onPressed: _saving ? null : () => _save(useRandom: true),
                      icon: const Icon(Icons.refresh_rounded, color: gold),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
              child: Text(
                'Choose at least three topics. We will tune your posts and reels around them, while keeping your feed active when a topic has no content yet.',
                style: const TextStyle(
                  color: secondaryText,
                  height: 1.45,
                  fontSize: 14,
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.35,
                ),
                itemCount: interestCategories.length,
                itemBuilder: (context, index) {
                  final category = interestCategories[index];
                  final selected = _selected.contains(category.name);
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _saving
                        ? null
                        : () => setState(() {
                            if (selected) {
                              _selected.remove(category.name);
                            } else {
                              _selected.add(category.name);
                            }
                          }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: selected
                            ? purple.withValues(alpha: 0.22)
                            : surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? gold
                              : Colors.white.withValues(alpha: 0.08),
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: selected
                                    ? gold.withValues(alpha: 0.18)
                                    : Colors.white.withValues(alpha: 0.07),
                                child: Text(
                                  category.icon,
                                  style: const TextStyle(
                                    color: gold,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (selected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: gold,
                                  size: 20,
                                ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            category.name,
                            style: const TextStyle(
                              color: primaryText,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            category.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: secondaryText,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _saving || _selected.length < 3
                          ? null
                          : () => _save(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: background,
                        disabledBackgroundColor: Colors.white.withValues(
                          alpha: 0.10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: background,
                              ),
                            )
                          : Text(
                              'Continue with ${_selected.length} topics',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                  if (widget.isOnboarding)
                    TextButton(
                      onPressed: _saving ? null : () => _save(useRandom: true),
                      child: const Text(
                        'Skip for now',
                        style: TextStyle(color: secondaryText),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
