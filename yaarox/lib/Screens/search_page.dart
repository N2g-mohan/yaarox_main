import 'package:flutter/material.dart';
import '../Api_services/user_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/api_config.dart';
import '../Main_page/profile_page.dart';
import '../Main_page/home_page.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();

  final UserService userService = UserService();
  final PostService postService = PostService();
  final ReelService reelService = ReelService();

  String searchType = 'Accounts';
  List<Map<String, dynamic>> searchResults = [];

  bool isSearching = false;

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);

  final List<String> menuOptions = ['Accounts', 'Posts', 'Reels'];

  bool _isUserVerified(Map<String, dynamic> user) {
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  void _onSearchTap() {
    setState(() {});
  }

  void _onSearchUnfocus() {
    FocusScope.of(context).unfocus();
  }

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        searchResults = [];
      });
      return;
    }

    setState(() => isSearching = true);

    if (searchType == 'Accounts') {
      final response = await userService.searchUsers(query);

      if (response.success) {
        setState(() {
          searchResults = response.data ?? [];
          isSearching = false;
        });
      } else {
        setState(() => isSearching = false);
      }
    } else if (searchType == 'Posts') {
      final response = await postService.searchPosts(query);

      if (response.success) {
        setState(() {
          searchResults = response.data ?? [];
          isSearching = false;
        });
      } else {
        setState(() => isSearching = false);
      }
    } else if (searchType == 'Reels') {
      final response = await reelService.searchReels(query);

      if (response.success) {
        setState(() {
          searchResults = response.data ?? [];
          isSearching = false;
        });
      } else {
        setState(() => isSearching = false);
      }
    }
  }

  void _onMenuSelected(String value) {
    setState(() {
      searchType = value;

      if (_searchController.text.isNotEmpty) {
        _performSearch(_searchController.text);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onSearchUnfocus,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: _background,
        body: Stack(
          children: [
            const Positioned.fill(child: _SearchLuxuryBackground()),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildLuxuryHeader(),
                  _buildSearchSection(),
                  Expanded(child: _buildSearchBody()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxuryHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'DISCOVER',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                  ),
                ),
                SizedBox(height: 4),
                _GoldHeaderIndicator(),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.maybePop(context);
                  },
                  borderRadius: BorderRadius.circular(17),
                  child: Ink(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: _surface.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: _borderColor),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: _luxuryGold,
                      size: 21,
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: PopupMenuButton<String>(
                tooltip: 'Search type',
                color: _surfaceLight,
                elevation: 18,
                position: PopupMenuPosition.under,
                onSelected: _onMenuSelected,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _luxuryGold.withValues(alpha: 0.16)),
                ),
                itemBuilder: (BuildContext context) {
                  return menuOptions.map((String choice) {
                    return PopupMenuItem<String>(
                      value: choice,
                      child: _buildPopupMenuItem(choice),
                    );
                  }).toList();
                },
                child: Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: _surface.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: _borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 15,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: _textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopupMenuItem(String choice) {
    final bool isSelected = searchType == choice;

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isSelected
                ? _luxuryGold.withValues(alpha: 0.13)
                : _background.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getSearchTypeIcon(choice),
            color: isSelected ? _luxuryGold : _textSecondary,
            size: 18,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            choice,
            style: TextStyle(
              color: isSelected ? _textPrimary : _textSecondary,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (isSelected)
          const Icon(Icons.check_circle_rounded, color: _luxuryGold, size: 18),
      ],
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _surfaceLight.withValues(alpha: 0.98),
                      _surface.withValues(alpha: 0.95),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 28,
                      offset: const Offset(0, 13),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onTap: _onSearchTap,
                  onChanged: (value) {
                    _performSearch(value);
                  },
                  cursorColor: _luxuryGold,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search $searchType...',
                    hintStyle: TextStyle(
                      color: _textSecondary.withValues(alpha: 0.64),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _luxuryGold,
                      size: 22,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: () {
                              _searchController.clear();

                              setState(() {
                                searchResults = [];
                              });
                            },
                            icon: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: _background.withValues(alpha: 0.48),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: _textSecondary,
                                size: 17,
                              ),
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: _background.withValues(alpha: 0.52),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: _luxuryGold.withValues(alpha: 0.52),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildSearchTypeSelector(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchTypeSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor.withValues(alpha: 0.86)),
      ),
      child: Row(
        children: menuOptions.map((option) {
          final bool isSelected = searchType == option;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: () {
                    _onMenuSelected(option);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [_luxuryGold, _lightGold],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: _luxuryGold.withValues(alpha: 0.20),
                                blurRadius: 15,
                                offset: const Offset(0, 7),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _getSearchTypeIcon(option),
                          size: 17,
                          color: isSelected
                              ? const Color(0xFF19140B)
                              : _textSecondary,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            option,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected
                                  ? const Color(0xFF19140B)
                                  : _textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  IconData _getSearchTypeIcon(String type) {
    if (type == 'Accounts') {
      return Icons.people_alt_outlined;
    }

    if (type == 'Posts') {
      return Icons.grid_view_rounded;
    }

    return Icons.play_circle_outline_rounded;
  }

  Widget _buildSearchBody() {
    if (isSearching) {
      return _buildLoadingState();
    }

    if (_searchController.text.isEmpty) {
      return _buildInitialState();
    }

    if (searchResults.isEmpty) {
      return _buildNoResultsState();
    }

    return _buildSearchResults();
  }

  Widget _buildLoadingState() {
    return Center(
      child: Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: _surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(29),
          border: Border.all(color: _luxuryGold.withValues(alpha: 0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 26,
              offset: const Offset(0, 13),
            ),
          ],
        ),
        child: const Center(
          child: SizedBox(
            width: 31,
            height: 31,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: _luxuryGold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInitialState() {
    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 390),
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 28),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _surfaceLight.withValues(alpha: 0.96),
                _surface.withValues(alpha: 0.94),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.26),
                blurRadius: 32,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _luxuryGold.withValues(alpha: 0.20),
                      _luxuryGold.withValues(alpha: 0.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.manage_search_rounded,
                  color: _luxuryGold,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Discover something new',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Search for accounts, posts and reels from one place.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textSecondary.withValues(alpha: 0.86),
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: _luxuryGold.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.17),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getSearchTypeIcon(searchType),
                      color: _luxuryGold,
                      size: 16,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Searching $searchType',
                      style: const TextStyle(
                        color: _luxuryGold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResultsState() {
    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(27),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: 0.93),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: _textSecondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.search_off_rounded,
                  color: _textSecondary,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'No results found',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We could not find any $searchType matching your search.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (searchType == 'Accounts') {
      return _buildAccountsResults();
    } else if (searchType == 'Posts') {
      return _buildPostsResults();
    } else {
      return _buildReelsResults();
    }
  }

  Widget _buildAccountsResults() {
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: ListView.builder(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        itemCount: searchResults.length,
        itemBuilder: (context, index) {
          final user = searchResults[index];

          final profilePicture = user['profilePicture'];

          final bool hasProfilePicture =
              profilePicture != null && profilePicture.toString().isNotEmpty;

          return Container(
            margin: const EdgeInsets.only(bottom: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _surfaceLight.withValues(alpha: 0.95),
                  _surface.withValues(alpha: 0.94),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: _borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.19),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(23),
                onTap: () {
                  final viewUserId =
                      user['id']?.toString() ?? user['_id']?.toString();

                  if (viewUserId == null || viewUserId.isEmpty) {
                    return;
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProfilePage(viewUserId: viewUserId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [_luxuryGold, _lightGold],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 25,
                          backgroundColor: _surfaceLight,
                          backgroundImage: hasProfilePicture
                              ? NetworkImage(
                                  getAbsoluteImageUrl(profilePicture),
                                )
                              : null,
                          child: !hasProfilePicture
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: _textSecondary,
                                  size: 24,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user['username'] ?? 'Unknown',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (_isUserVerified(user)) ...[
                                  const SizedBox(width: 5),
                                  const VerifiedBadge(size: 15),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              user['fullName'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _textSecondary.withValues(alpha: 0.80),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _luxuryGold.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: _luxuryGold.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${user['followers'] ?? 0}',
                              style: const TextStyle(
                                color: _luxuryGold,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Followers',
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: _textSecondary,
                        size: 15,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPostsResults() {
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: GridView.builder(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
        itemCount: searchResults.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.88,
        ),
        itemBuilder: (context, index) {
          final post = searchResults[index];
          final title = post['title']?.toString().trim().isNotEmpty == true
              ? post['title'].toString()
              : post['caption']?.toString() ?? 'Post';
          final textPreview =
              post['caption']?.toString().trim().isNotEmpty == true
              ? post['caption'].toString()
              : post['description']?.toString() ?? '';
          final mediaList =
              (post['media'] is List && (post['media'] as List).isNotEmpty)
              ? post['media'] as List
              : ((post['images'] is List && (post['images'] as List).isNotEmpty)
                    ? post['images'] as List
                    : ((post['image'] != null &&
                              post['image'].toString().isNotEmpty)
                          ? [post['image']]
                          : []));
          final imageUrl = getAbsoluteImageUrl(
            mediaList.isNotEmpty
                ? (mediaList.first is Map
                      ? mediaList.first['url']?.toString()
                      : mediaList.first?.toString())
                : '',
          );

          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PostDetailPage(post: post),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    if (imageUrl.isNotEmpty)
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: _surfaceLight,
                            child: const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: _luxuryGold,
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return _buildMediaFallback(
                            icon: Icons.image_not_supported_outlined,
                          );
                        },
                      )
                    else
                      _buildMediaFallback(icon: Icons.image_outlined),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (textPreview.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              textPreview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.46),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.post_add_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReelsResults() {
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: GridView.builder(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
        itemCount: searchResults.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.78,
        ),
        itemBuilder: (context, index) {
          final reel = searchResults[index];
          final title = reel['title']?.toString().trim().isNotEmpty == true
              ? reel['title'].toString()
              : reel['caption']?.toString() ?? 'Reel';
          final textPreview =
              reel['caption']?.toString().trim().isNotEmpty == true
              ? reel['caption'].toString()
              : reel['description']?.toString() ?? '';
          final thumbnailUrl = getAbsoluteImageUrl(
            reel['thumbnail']?.toString().isNotEmpty == true
                ? reel['thumbnail'].toString()
                : reel['thumbnailUrl']?.toString().isNotEmpty == true
                ? reel['thumbnailUrl'].toString()
                : reel['videoUrl']?.toString() ?? '',
          );

          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReelDetailPage(reel: reel),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 16,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    if (thumbnailUrl.isNotEmpty)
                      Image.network(
                        thumbnailUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: _surfaceLight,
                            child: const Center(
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: _luxuryGold,
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return _buildMediaFallback(
                            icon: Icons.videocam_off_outlined,
                          );
                        },
                      )
                    else
                      _buildMediaFallback(icon: Icons.videocam_outlined),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.48),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          if (textPreview.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              textPreview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMediaFallback({required IconData icon}) {
    return Container(
      color: _surfaceLight,
      child: Center(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _background.withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderColor),
          ),
          child: Icon(icon, color: _textSecondary, size: 24),
        ),
      ),
    );
  }
}

class _SearchLuxuryBackground extends StatelessWidget {
  const _SearchLuxuryBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF07090F), Color(0xFF0C1018), Color(0xFF07090F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SizedBox.expand(),
        ),
        Positioned(
          top: -125,
          right: -100,
          child: Container(
            width: 285,
            height: 285,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFD9B66F).withValues(alpha: 0.11),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: -145,
          child: Container(
            width: 325,
            height: 325,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF6C63FF).withValues(alpha: 0.065),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GoldHeaderIndicator extends StatelessWidget {
  const _GoldHeaderIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 29,
      height: 3,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD9B66F), Color(0xFFF4D99B)],
        ),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD9B66F).withValues(alpha: 0.35),
            blurRadius: 8,
          ),
        ],
      ),
    );
  }
}

class _NoStretchScrollBehavior extends ScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
