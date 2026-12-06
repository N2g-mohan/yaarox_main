import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'challenge_category_detail_screen.dart';
import '../../../Api_services/challenge_category_service.dart';
import '../widgets/user_header_widget.dart';
import '../reward_store/reward_store_page.dart';

class AllChallengeCategoriesPage extends StatefulWidget {
  const AllChallengeCategoriesPage({super.key});

  @override
  State<AllChallengeCategoriesPage> createState() =>
      _AllChallengeCategoriesPageState();
}

class _AllChallengeCategoriesPageState
    extends State<AllChallengeCategoriesPage> {
  String _searchQuery = '';
  List<BackendCategoryMeta> _categories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final list = await ChallengeCategoryService.fetchAllCategories();
    if (!mounted) return;
    setState(() {
      _categories = list;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredCategories = _categories.where((c) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      return c.title.toLowerCase().contains(query) ||
          c.tagline.toLowerCase().contains(query) ||
          c.subtitle.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.storyViewerAccentDeepBlack,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar
            _buildHeader(context),

            // Search Bar
            _buildSearchBar(),

            const SizedBox(height: 16),

            // Grid of categories
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.challengeAccentPurple,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadCategories,
                      color: AppColors.challengeAccentPurple,
                      backgroundColor: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'All Categories (${filteredCategories.length})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 14),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredCategories.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 0.95,
                                    ),
                                itemBuilder: (context, index) {
                                  final cat = filteredCategories[index];
                                  return _buildCategoryCard(context, cat);
                                },
                              ),
                              const SizedBox(height: 30),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),

            // Bottom Nav Bar
            _buildBottomNavigationBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.challengeCategoriesBorderDarkBlueShade3,
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Text(
                'Challenge Categories',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const UserProfileHeaderAvatar(size: 36),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.challengeCategoriesAccentDeepCharcoalShade2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade2, width: 1),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppColors.challengeCategoriesIconBlue,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'Search categories or challenges...',
                  hintStyle: TextStyle(color: AppColors.challengeCategoriesTextBlue, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
              ),
            ),
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: () => setState(() => _searchQuery = ''),
                child: const Icon(
                  Icons.close_rounded,
                  color: AppColors.challengeCategoriesIconBlue,
                  size: 18,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard(BuildContext context, BackendCategoryMeta cat) {
    final cleanTitle = cat.title.replaceAll('\n', ' ');

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChallengeCategoryDetailScreen(
              categoryId: cat.id,
              preloadedMeta: cat,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.challengeCategoriesAccentDeepCharcoalShade2,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: cat.primaryColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: cat.badgeBgColor.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: cat.primaryColor.withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      cat.categoryIcon,
                      color: cat.secondaryColor,
                      size: 22,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.challengeCategoriesAccentDarkCharcoal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: AppColors.challengeCategoriesIconLightGold,
                        size: 13,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        cat.rating,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cleanTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  cat.tagline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cat.primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      color: Colors.white.withValues(alpha: 0.4),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      cat.participants,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: cat.primaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${cat.challengesCount} tasks',
                    style: TextStyle(
                      color: cat.primaryColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    const items = [
      {'icon': Icons.home_rounded, 'label': 'Home'},
      {'icon': Icons.emoji_events_rounded, 'label': 'Challenges'},
      {'icon': Icons.add_box_rounded, 'label': 'Create'},
      {'icon': Icons.storefront_rounded, 'label': 'Store'},
      {'icon': Icons.person_rounded, 'label': 'Profile'},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.challengeCategoriesAccentDeepCharcoalShade1,
        border: Border(top: BorderSide(color: AppColors.challengeCategoriesBorderDarkBlueShade1, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (i) {
          final isActive = i == 1;
          return GestureDetector(
            onTap: () {
              if (i == 3) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RewardStorePage(userCoins: 0),
                  ),
                );
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  items[i]['icon'] as IconData,
                  color: isActive
                      ? AppColors.challengeAccentPurple
                      : AppColors.challengeCategoriesAccentMutedBlue,
                  size: 22,
                ),
                const SizedBox(height: 3),
                Text(
                  items[i]['label'] as String,
                  style: TextStyle(
                    color: isActive
                        ? AppColors.challengeAccentPurple
                        : AppColors.challengeCategoriesAccentMutedBlue,
                    fontSize: 9.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
