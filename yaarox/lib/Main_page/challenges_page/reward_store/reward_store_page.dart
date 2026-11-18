import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../Api_services/reward_store_service.dart';
import '../../../Api_services/auth_service.dart';
import '../../../Models/reward_store_models.dart';
import 'reward_detail_sheet.dart';
import 'my_purchases_page.dart';
import 'my_rewards_page.dart';

// ═══════════════════════════════════════════════════════════════
//  YAAROX REWARD STORE  –  Premium Luxury Edition
//  Design language: matches AdventureChallengePage exactly.
//    • Dark obsidian bg  #090A10
//    • Cards  #12141E / #1A1D2A
//    • Purple accent  #7557F6 / #A58DFF
//    • Gold ROX  #FFC95C / #FF8D4D
//    • BorderRadius 18-22  like challenge cards
//    • SectionHeaders like _buildSectionHeader()
//    • Hero-banner carousel at the top (like challenge hero)
//    • Category horizontal chips (like challenge categories grid)
//    • Horizontal featured carousel (like missions scroll)
//    • Vertical list reward cards (like challenge cards)
// ═══════════════════════════════════════════════════════════════

class RewardStorePage extends StatefulWidget {
  final int userCoins;
  const RewardStorePage({super.key, this.userCoins = 0});

  @override
  State<RewardStorePage> createState() => _RewardStorePageState();
}

class _RewardStorePageState extends State<RewardStorePage>
    with SingleTickerProviderStateMixin {
  // ── Palette (matches challenge page exactly) ───────────────────
  static const Color _bg = Color(0xFF090A10);
  static const Color _card = Color(0xFF12141E);
  static const Color _cardMid = Color(0xFF1A1D2A);
  static const Color _purple = Color(0xFF7557F6);
  static const Color _purpleL = Color(0xFFA58DFF);
  static const Color _gold = Color(0xFFFFC95C);
  static const Color _goldD = Color(0xFFFF8D4D);
  static const Color _textSec = Color(0xFF9C9EAC);
  static const Color _textMuted = Color(0xFF5C5F6F);
  static const Color _border = Color(0xFF1A1D2A);

  // Featured horizontal card
  static const double _featW = 220.0;
  static const double _featH = 135.0;

  // ── State ──────────────────────────────────────────────────────
  late final TabController _tabCtrl;
  final RewardStoreService _svc = RewardStoreService();

  // current tab: 0 = IN_APP, 1 = REAL_WORLD
  int _tab = 0;

  bool _loading = true;
  String? _error;

  List<RewardItemModel> _featured = [];
  List<RewardItemModel> _items = [];
  String? _selCat;
  int _page = 1;
  bool _hasMore = false;

  int _rox = 0;
  bool _roxLoading = true;

  // Hero banner slides (static, like challenge page)
  static const _banners = [
    {
      'emoji': '🪙',
      'tag': 'ROX REWARD STORE',
      'title': 'Spend Your',
      'title2': 'ROX Coins',
      'sub': 'Unlock exclusive perks, vouchers & real-world prizes!',
      'grad': [Color(0xFF1B0E4D), Color(0xFF2D1B69)],
      'accent': Color(0xFF7557F6),
    },
    {
      'emoji': '✨',
      'tag': 'IN-APP PERKS',
      'title': 'Supercharge',
      'title2': 'Your Profile',
      'sub': 'Grab boosts, streak freezes, exclusive content & more.',
      'grad': [Color(0xFF0D2340), Color(0xFF0A3A5C)],
      'accent': Color(0xFF43D5ED),
    },
    {
      'emoji': '🎁',
      'tag': 'REAL-WORLD REWARDS',
      'title': 'Win Amazing',
      'title2': 'Real Prizes',
      'sub': 'Redeem ROX for vouchers, merchandise & premium rewards.',
      'grad': [Color(0xFF3B2000), Color(0xFF5C3800)],
      'accent': Color(0xFFD4A853),
    },
  ];

  int _bannerIdx = 0;
  late final PageController _pageCtrl;

  static const _iaCats = <Map<String, dynamic>>[
    {'v': null, 'l': 'All', 'i': Icons.apps_rounded, 'c': Color(0xFF7557F6)},
    {
      'v': 'PROFILE_CUSTOMIZATION',
      'l': 'Profile',
      'i': Icons.person_rounded,
      'c': Color(0xFF7C4DFF),
    },
    {
      'v': 'CREATOR_BOOST',
      'l': 'Boost',
      'i': Icons.rocket_launch_rounded,
      'c': Color(0xFF2979FF),
    },
    {
      'v': 'CHALLENGE_ENTRY',
      'l': 'Challenge',
      'i': Icons.flag_rounded,
      'c': Color(0xFFE91E63),
    },
    {
      'v': 'STREAK_FREEZE',
      'l': 'Streak',
      'i': Icons.ac_unit_rounded,
      'c': Color(0xFF00BCD4),
    },
    {
      'v': 'EXCLUSIVE_CONTENT',
      'l': 'Exclusive',
      'i': Icons.star_rounded,
      'c': Color(0xFFFF9800),
    },
  ];

  static const _rwCats = <Map<String, dynamic>>[
    {'v': null, 'l': 'All', 'i': Icons.apps_rounded, 'c': Color(0xFF7557F6)},
    {
      'v': 'EASY_REWARD',
      'l': 'Easy',
      'i': Icons.card_giftcard_rounded,
      'c': Color(0xFF4CAF50),
    },
    {
      'v': 'VOUCHER',
      'l': 'Vouchers',
      'i': Icons.confirmation_number_rounded,
      'c': Color(0xFF2196F3),
    },
    {
      'v': 'PREMIUM_REWARD',
      'l': 'Premium',
      'i': Icons.workspace_premium_rounded,
      'c': Color(0xFF9C27B0),
    },
    {
      'v': 'LIMITED_EDITION',
      'l': 'Limited',
      'i': Icons.bolt_rounded,
      'c': Color(0xFFFF5252),
    },
    {
      'v': 'MERCHANDISE',
      'l': 'Merch',
      'i': Icons.shopping_bag_rounded,
      'c': Color(0xFF795548),
    },
  ];

  List<Map<String, dynamic>> get _cats => _tab == 0 ? _iaCats : _rwCats;
  String get _type => _tab == 0 ? 'IN_APP' : 'REAL_WORLD';

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) {
        setState(() {
          _tab = _tabCtrl.index;
          _selCat = null;
          _items = [];
          _featured = [];
          _page = 1;
        });
        _load();
      }
    });
    if (widget.userCoins > 0) {
      _rox = widget.userCoins;
      _roxLoading = false;
    }
    _loadRox();
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRox() async {
    try {
      final res = await AuthService().getProfile();
      if (res.success && res.data != null) {
        final v = res.data!['roxBalance'];
        if (v != null && mounted) {
          setState(() {
            _rox = v is int ? v : (int.tryParse(v.toString()) ?? _rox);
            _roxLoading = false;
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _roxLoading = false);
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _items = [];
        _featured = [];
      });
    } else if (!_loading) {
      setState(() => _loading = true);
    }

    try {
      // Featured
      final fr = await _svc.getCatalog(type: _type, featured: true, limit: 6);
      if (fr.success && fr.data != null && mounted)
        setState(() => _featured = fr.data!.rewards);

      // Catalog
      final res = await _svc.getCatalog(
        type: _type,
        category: _selCat,
        page: refresh ? 1 : _page,
        limit: 20,
      );
      if (!mounted) return;
      if (res.success && res.data != null) {
        setState(() {
          _items = refresh
              ? res.data!.rewards
              : [..._items, ...res.data!.rewards];
          _hasMore = res.data!.page < res.data!.totalPages;
          _page = res.data!.page + 1;
          _loading = false;
        });
      } else {
        setState(() {
          _error = res.error ?? 'Failed to load';
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Connection error';
          _loading = false;
        });
    }
  }

  void _open(RewardItemModel r) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RewardDetailSheet(
      reward: r,
      roxBalance: _rox,
      onPurchaseSuccess: (nb) {
        setState(() => _rox = nb);
        _load(refresh: true);
      },
    ),
  );

  // ════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 250 &&
              Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        },
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(),
              Expanded(
                child: _loading && _items.isEmpty
                    ? _skeleton()
                    : _error != null && _items.isEmpty
                    ? _errW(_error!, () => _load(refresh: true))
                    : RefreshIndicator(
                        onRefresh: () => _load(refresh: true),
                        color: _purple,
                        backgroundColor: _card,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          slivers: [
                            // ① Available ROX Balance Card (In-page luxury banner)
                            SliverToBoxAdapter(
                              child: _buildAvailableBalanceCard(),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 16),
                            ),

                            // ② Hero banners (like challenge page carousel)
                            SliverToBoxAdapter(child: _heroBanners()),
                            SliverToBoxAdapter(
                              child: const SizedBox(height: 10),
                            ),
                            SliverToBoxAdapter(child: _bannerDots()),
                            SliverToBoxAdapter(
                              child: const SizedBox(height: 20),
                            ),

                            // ③ Tab switcher (IN-APP / REAL-WORLD) – luxury pill style
                            SliverToBoxAdapter(child: _tabPills()),
                            SliverToBoxAdapter(
                              child: const SizedBox(height: 18),
                            ),

                            // ④ Featured horizontal scroll (like missions)
                            if (_featured.isNotEmpty) ...[
                              SliverToBoxAdapter(
                                child: _sectionHeader(
                                  '✨ Featured Rewards',
                                  'See all',
                                  () {},
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: const SizedBox(height: 12),
                              ),
                              SliverToBoxAdapter(child: _featuredScroll()),
                              SliverToBoxAdapter(
                                child: const SizedBox(height: 22),
                              ),
                            ],

                            // ⑤ Category filter chips
                            SliverToBoxAdapter(
                              child: _sectionHeader(
                                _tab == 0
                                    ? 'In-App Perks'
                                    : 'Real-World Rewards',
                                '',
                                () {},
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: const SizedBox(height: 12),
                            ),
                            SliverToBoxAdapter(child: _catChips()),
                            SliverToBoxAdapter(
                              child: const SizedBox(height: 14),
                            ),

                            // ⑥ Reward list (vertical cards like challenge cards)
                            if (_items.isEmpty && !_loading)
                              SliverFillRemaining(child: _emptyW())
                            else
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  MediaQuery.of(context).padding.bottom + 32,
                                ),
                                sliver: SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (ctx, i) {
                                      if (i == _items.length) {
                                        if (_hasMore) {
                                          _load();
                                          return const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(20),
                                              child: CircularProgressIndicator(
                                                color: _purple,
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          );
                                        }
                                        return null;
                                      }
                                      return _rewardCard(_items[i]);
                                    },
                                    childCount:
                                        _items.length + (_hasMore ? 1 : 0),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header (Clean top bar, zero overflow) ──────────────────────
  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Back + title
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Reward Store',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        // History & Rewards actions (No ROX chip in app bar -> Zero overflow!)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconBtn(
              Icons.receipt_long_rounded,
              _textSec,
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyPurchasesPage()),
              ),
            ),
            const SizedBox(width: 8),
            _iconBtn(
              Icons.emoji_events_rounded,
              _purpleL,
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyRewardsPage()),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _iconBtn(IconData icon, Color color, VoidCallback tap) =>
      GestureDetector(
        onTap: tap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      );

  // ── Available ROX Balance Card (Luxury banner inside page) ─────
  Widget _buildAvailableBalanceCard() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B1408), Color(0xFF141622)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _gold.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFD4920A), Color(0xFFFF8D4D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: _gold.withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Center(
              child: Text('🪙', style: TextStyle(fontSize: 24)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'YOUR AVAILABLE ROX BALANCE',
                  style: TextStyle(
                    color: Color(0xFFFFC95C),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 3),
                _roxLoading
                    ? const SizedBox(
                        width: 80,
                        height: 18,
                        child: LinearProgressIndicator(
                          backgroundColor: Colors.transparent,
                          color: Color(0xFFFFC95C),
                        ),
                      )
                    : Row(
                        children: [
                          Text(
                            _fmt(_rox),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'ROX',
                            style: TextStyle(
                              color: Color(0xFFFFC95C),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _cardMid,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt_rounded, size: 14, color: Color(0xFFFFC95C)),
                SizedBox(width: 3),
                Text(
                  'Live',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  // ── Hero banners (like challenge carousel) ─────────────────────
  Widget _heroBanners() => SizedBox(
    height: 150,
    child: PageView.builder(
      controller: _pageCtrl,
      itemCount: _banners.length,
      onPageChanged: (i) => setState(() => _bannerIdx = i),
      itemBuilder: (ctx, i) => _heroBanner(_banners[i]),
    ),
  );

  Widget _heroBanner(Map<String, dynamic> b) {
    final grads = b['grad'] as List<Color>;
    final accent = b['accent'] as Color;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: grads,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tag badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Text(
              '${b['emoji']}  ${b['tag']}',
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const Spacer(),
          Text(
            b['title'] as String,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          Text(
            b['title2'] as String,
            style: TextStyle(
              color: accent,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            b['sub'] as String,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerDots() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(_banners.length, (i) {
      final active = _bannerIdx == i;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        width: active ? 22 : 6,
        height: 6,
        decoration: BoxDecoration(
          color: active ? _purple : const Color(0xFF282A3A),
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }),
  );

  // ── Tab pills (like feature banners) ──────────────────────────
  Widget _tabPills() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Row(
      children: [
        Expanded(
          child: _tabPill(
            0,
            '✨',
            'IN-APP PERKS',
            [const Color(0xFF2D1B69), const Color(0xFF3D2085)],
            const Color(0xFF5B38C0),
            _purpleL,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _tabPill(
            1,
            '🌍',
            'REAL-WORLD',
            [const Color(0xFF3B2400), const Color(0xFF5C3800)],
            const Color(0xFF8B6520),
            _gold,
          ),
        ),
      ],
    ),
  );

  Widget _tabPill(
    int idx,
    String emoji,
    String label,
    List<Color> grads,
    Color border,
    Color accent,
  ) {
    final active = _tab == idx;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _tabCtrl.animateTo(idx);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: active
              ? LinearGradient(
                  colors: grads,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: active ? null : _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? border : _border,
            width: active ? 1.2 : 1,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: active ? border.withValues(alpha: 0.7) : _cardMid,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: active ? Colors.white : _textSec,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '$emoji  ${idx == 0 ? 'Perks & Boosts' : 'Prizes & Merch'}',
              style: TextStyle(
                color: active ? Colors.white : _textSec,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              idx == 0 ? 'Instant activation' : 'Delivered to you',
              style: TextStyle(
                color: active ? accent : _textMuted,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Section header (exact match of challenge page) ─────────────
  Widget _sectionHeader(String title, String action, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (action.isNotEmpty)
              GestureDetector(
                onTap: onTap,
                child: Text(
                  action,
                  style: const TextStyle(
                    color: _purpleL,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      );

  // ── Featured horizontal scroll (like personalized missions) ────
  Widget _featuredScroll() => SizedBox(
    height: _featH,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _featured.length,
      itemBuilder: (ctx, i) => _featCard(_featured[i]),
    ),
  );

  Widget _featCard(RewardItemModel r) {
    final c = _cc(r.category);
    return GestureDetector(
      onTap: () => _open(r),
      child: Container(
        width: _featW,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
          // no overflow possible – mainAxisSize.min + no Spacer
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top row: category icon + badges
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(_ci(r.category), color: c, size: 18),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (r.isFeatured)
                      _pill('★', _purple.withValues(alpha: 0.25), _purpleL),
                    if (r.isLimited) ...[
                      const SizedBox(width: 4),
                      _pill(
                        'LTD',
                        const Color(0xFFFF5252).withValues(alpha: 0.15),
                        const Color(0xFFFF5252),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            // Title
            Text(
              r.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            // Bottom row: price + CTA
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('🪙', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 3),
                    Text(
                      _fmt(r.roxCost),
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (!r.isSoldOut)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_purple, _purpleL],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      r.isInApp ? 'GET' : 'REDEEM',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Text(
                    'SOLD OUT',
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Category filter chips ──────────────────────────────────────
  Widget _catChips() => SizedBox(
    height: 44,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      itemCount: _cats.length,
      itemBuilder: (ctx, i) {
        final cat = _cats[i];
        final active = _selCat == cat['v'];
        final color = cat['c'] as Color;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() {
              _selCat = cat['v'] as String?;
              _items = [];
              _page = 1;
            });
            _load();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            decoration: BoxDecoration(
              color: active ? color.withValues(alpha: 0.18) : _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: active ? color.withValues(alpha: 0.6) : _border,
                width: active ? 1.2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  cat['i'] as IconData,
                  size: 13,
                  color: active ? color : _textSec,
                ),
                const SizedBox(width: 6),
                Text(
                  cat['l'] as String,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? color : _textSec,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  // ── Reward card (like challenge list card) ─────────────────────
  Widget _rewardCard(RewardItemModel r) {
    final c = _cc(r.category);
    final lowStock = !r.unlimitedStock && r.stock > 0 && r.stock < 10;

    return GestureDetector(
      onTap: r.isSoldOut ? null : () => _open(r),
      child: Opacity(
        opacity: r.isSoldOut ? 0.55 : 1.0,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: r.isFeatured ? _purple.withValues(alpha: 0.4) : _border,
              width: r.isFeatured ? 1.2 : 1,
            ),
            boxShadow: r.isFeatured
                ? [
                    BoxShadow(
                      color: _purple.withValues(alpha: 0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              // Icon
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.withValues(alpha: 0.3)),
                ),
                child: Icon(_ci(r.category), color: c, size: 26),
              ),
              const SizedBox(width: 14),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title row + badges
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (r.isFeatured)
                          _pill(
                            'FEATURED',
                            _purple.withValues(alpha: 0.2),
                            _purpleL,
                          ),
                        if (r.isLimited) ...[
                          const SizedBox(width: 4),
                          _pill(
                            'LIMITED',
                            const Color(0xFFFF5252).withValues(alpha: 0.15),
                            const Color(0xFFFF5252),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    // Category + low stock
                    Row(
                      children: [
                        Text(
                          r.categoryDisplayName,
                          style: TextStyle(color: _textSec, fontSize: 11),
                        ),
                        if (lowStock) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: _goldD.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${r.stock} left',
                              style: const TextStyle(
                                color: _goldD,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Price + CTA row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text('🪙', style: TextStyle(fontSize: 14)),
                            const SizedBox(width: 4),
                            Text(
                              _fmt(r.roxCost),
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              ' ROX',
                              style: TextStyle(
                                color: _textSec,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        if (r.isSoldOut)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _cardMid,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'SOLD OUT',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [_purple, _purpleL],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: _purple.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Text(
                              r.isInApp ? 'GET' : 'REDEEM',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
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

  // ── Skeleton ───────────────────────────────────────────────────
  Widget _skeleton() => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          // Fake banner
          Container(
            height: 150,
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          const SizedBox(height: 20),
          // Fake cards
          ...List.generate(
            4,
            (_) => Container(
              height: 90,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: _card,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _cardMid,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sh(double.infinity, 13),
                        const SizedBox(height: 7),
                        _sh(120, 10),
                        const SizedBox(height: 10),
                        _sh(180, 10),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _sh(double w, double h) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: _cardMid,
      borderRadius: BorderRadius.circular(6),
    ),
  );

  Widget _errW(String e, VoidCallback retry) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 56,
            color: Color(0xFF5C5F6F),
          ),
          const SizedBox(height: 16),
          Text(
            e,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _textSec, fontSize: 15),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: retry,
            style: ElevatedButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try Again'),
          ),
        ],
      ),
    ),
  );

  Widget _emptyW() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.storefront_rounded, size: 72, color: _textMuted),
          const SizedBox(height: 16),
          const Text(
            'No rewards here yet',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check back soon — new perks drop regularly!',
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSec, fontSize: 14),
          ),
        ],
      ),
    ),
  );

  // ── Micro helpers ──────────────────────────────────────────────
  Widget _pill(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800),
    ),
  );

  Color _cc(String cat) {
    switch (cat) {
      case 'PROFILE_CUSTOMIZATION':
        return const Color(0xFF7C4DFF);
      case 'CREATOR_BOOST':
        return const Color(0xFF2979FF);
      case 'CHALLENGE_ENTRY':
        return const Color(0xFFE91E63);
      case 'STREAK_FREEZE':
        return const Color(0xFF00BCD4);
      case 'EXCLUSIVE_CONTENT':
        return const Color(0xFFFF9800);
      case 'EASY_REWARD':
        return const Color(0xFF4CAF50);
      case 'VOUCHER':
        return const Color(0xFF2196F3);
      case 'PREMIUM_REWARD':
        return const Color(0xFF9C27B0);
      case 'LIMITED_EDITION':
        return const Color(0xFFFF5252);
      case 'MERCHANDISE':
        return const Color(0xFF795548);
      default:
        return _purple;
    }
  }

  IconData _ci(String cat) {
    switch (cat) {
      case 'PROFILE_CUSTOMIZATION':
        return Icons.person_rounded;
      case 'CREATOR_BOOST':
        return Icons.rocket_launch_rounded;
      case 'CHALLENGE_ENTRY':
        return Icons.flag_rounded;
      case 'STREAK_FREEZE':
        return Icons.ac_unit_rounded;
      case 'EXCLUSIVE_CONTENT':
        return Icons.star_rounded;
      case 'EASY_REWARD':
        return Icons.card_giftcard_rounded;
      case 'VOUCHER':
        return Icons.confirmation_number_rounded;
      case 'PREMIUM_REWARD':
        return Icons.workspace_premium_rounded;
      case 'LIMITED_EDITION':
        return Icons.bolt_rounded;
      case 'MERCHANDISE':
        return Icons.shopping_bag_rounded;
      default:
        return Icons.redeem_rounded;
    }
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)
      return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return n.toString();
  }
}
