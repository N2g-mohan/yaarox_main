import 'package:flutter/material.dart';

/// Yaarox — Coming Soon Page
///
/// Premium empty/placeholder state designed to match the Yaarox dark,
/// purple-neon visual language.
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({
    super.key,
    this.title = 'Coming Soon',
    this.subtitle = 'Something exciting is on the way.',
    this.featureName,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final String? featureName;
  final VoidCallback? onBack;

  static const Color _bg = Color(0xFF060914);
  static const Color _surface = Color(0xFF0E1426);
  static const Color _surface2 = Color(0xFF121A30);
  static const Color _text = Color(0xFFF7F5FF);
  static const Color _muted = Color(0xFFA7AFD0);
  static const Color _purple = Color(0xFF8B4DFF);
  static const Color _purple2 = Color(0xFFC16CFF);
  static const Color _border = Color(0x332F3C67);

  @override
  Widget build(BuildContext context) {
    final feature = featureName ?? 'A new Yaarox experience';

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Stack(
          children: [
            const _BackgroundGlow(),
            SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      MediaQuery.sizeOf(context).height -
                      MediaQuery.paddingOf(context).vertical,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
                  child: Column(
                    children: [
                      _buildTopBar(context),
                      const SizedBox(height: 34),
                      _buildHero(feature),
                      const SizedBox(height: 26),
                      _buildInfoCard(feature),
                      const SizedBox(height: 18),
                      _buildActions(context),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        _IconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: onBack ?? () => Navigator.of(context).maybePop(),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0x221A153C),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0x554E318E)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome_rounded, color: _purple2, size: 14),
              SizedBox(width: 6),
              Text(
                'YAAROX',
                style: TextStyle(
                  color: _purple2,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHero(String feature) {
    return Column(
      children: [
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 205,
                height: 205,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color(0x664E20B6),
                      Color(0x223E1B86),
                      Color(0x00060914),
                    ],
                    stops: [0.0, 0.52, 1.0],
                  ),
                ),
              ),
              Container(
                width: 142,
                height: 142,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF10162C),
                  border: Border.all(
                    color: const Color(0x663D2B78),
                    width: 1.2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x553F15A8),
                      blurRadius: 35,
                      spreadRadius: 3,
                    ),
                  ],
                ),
              ),
              Container(
                width: 105,
                height: 105,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF261453), Color(0xFF110D28)],
                  ),
                  border: Border.all(color: const Color(0xAA8B4DFF)),
                ),
                child: const Icon(
                  Icons.rocket_launch_rounded,
                  size: 48,
                  color: _purple2,
                ),
              ),
              const Positioned(top: 25, right: 31, child: _Sparkle(size: 18)),
              const Positioned(left: 29, bottom: 35, child: _Sparkle(size: 12)),
              const Positioned(right: 21, bottom: 57, child: _Sparkle(size: 9)),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _text,
            fontSize: 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _muted,
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          feature,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _purple2,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(String feature) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF11182E), Color(0xFF0C1224)],
        ),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.auto_awesome_rounded,
            title: 'Built for Yaarox',
            text: 'A polished new experience is being prepared.',
          ),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.bolt_rounded,
            title: 'Coming with more',
            text: 'New features and improvements are on the way.',
          ),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.favorite_border_rounded,
            title: 'Made for you',
            text: 'We are working to make $feature worth the wait.',
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              gradient: const LinearGradient(colors: [_purple, _purple2]),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x663F13A5),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('We will let you know when it is ready.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none_rounded, size: 21),
                  SizedBox(width: 8),
                  Text(
                    'Notify me when it is ready',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 11),
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          style: TextButton.styleFrom(
            foregroundColor: _muted,
            minimumSize: const Size(120, 44),
          ),
          child: const Text(
            'Back to Yaarox',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _BackgroundGlow extends StatelessWidget {
  const _BackgroundGlow();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -130,
            right: -100,
            child: Container(
              width: 330,
              height: 330,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x553C1A82), Color(0x00060914)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -110,
            child: Container(
              width: 340,
              height: 340,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x402A1A6B), Color(0x00060914)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0x6610192E),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0x332F3C67)),
          ),
          child: Icon(icon, color: const Color(0xFFF7F5FF), size: 20),
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.auto_awesome_rounded,
      size: size,
      color: const Color(0xFFB56CFF),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: const Color(0x221F1645),
            border: Border.all(color: const Color(0x443E2B7B)),
          ),
          child: Icon(icon, color: const Color(0xFFB56CFF), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFF7F5FF),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: const TextStyle(
                  color: Color(0xFFA7AFD0),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// import 'package:flutter/material.dart';

// /// Yaarox AI — Design 1: Assistant Hub
// ///
// /// This screen is intentionally UI-first. It does not invent or replace any
// /// backend AI API. Connect the CTA callbacks to your existing AI service when
// /// that layer is ready.
// ///
// /// Required asset:
// ///   assets/images/robot.png
// class AIChatPage extends StatefulWidget {
//   const AIChatPage({
//     super.key,
//     this.onOpenChat,
//     this.onOpenCompanions,
//     this.onNavigate,
//   });

//   /// Called when the user starts a normal AI conversation.
//   final VoidCallback? onOpenChat;

//   /// Called when the user wants to choose another AI persona.
//   final VoidCallback? onOpenCompanions;

//   /// Optional app-level bottom-navigation callback.
//   final ValueChanged<int>? onNavigate;

//   @override
//   State<AIChatPage> createState() => _AIChatPageState();
// }

// class _AIChatPageState extends State<AIChatPage> {
//   static const Color _bg = Color(0xFF060A18);
//   static const Color _surface = Color(0xFF0E1428);
//   static const Color _surface2 = Color(0xFF121A32);
//   static const Color _purple = Color(0xFF8B4DFF);
//   static const Color _purple2 = Color(0xFFB56CFF);
//   static const Color _text = Color(0xFFF7F5FF);
//   static const Color _muted = Color(0xFFA5ADD0);
//   static const Color _border = Color(0x332D3A65);

//   int _selectedPersona = 0;

//   final List<_Persona> _personas = const [
//     _Persona('🤝', 'Best Friend', 'Fun & supportive'),
//     _Persona('❤️', 'Companion', 'Caring & friendly'),
//     _Persona('🧠', 'Mentor', 'Guidance & growth'),
//     _Persona('😎', 'Bro', 'Chill & funny'),
//   ];

//   final List<_Prompt> _prompts = const [
//     _Prompt('💡', 'How do I upload a reel on Yaarox?'),
//     _Prompt('🎁', 'Show my rewards'),
//     _Prompt('👥', 'Find people near me'),
//     _Prompt('💬', "Let's just talk"),
//   ];

//   void _showComingSoon(String title) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text('$title will connect to Yaarox AI here.'),
//         behavior: SnackBarBehavior.floating,
//         backgroundColor: const Color(0xFF171E38),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       ),
//     );
//   }

//   void _startChat() {
//     if (widget.onOpenChat != null) {
//       widget.onOpenChat!();
//       return;
//     }
//     _showComingSoon('Yaarox AI chat');
//   }

//   void _openCompanions() {
//     if (widget.onOpenCompanions != null) {
//       widget.onOpenCompanions!();
//       return;
//     }
//     _showComingSoon('AI Companions');
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bg,
//       body: SafeArea(
//         bottom: false,
//         child: Stack(
//           children: [
//             const _AmbientBackground(),
//             CustomScrollView(
//               physics: const BouncingScrollPhysics(),
//               slivers: [
//                 SliverToBoxAdapter(child: _buildHeader()),
//                 SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
//                   sliver: SliverToBoxAdapter(child: _buildHero()),
//                 ),
//                 SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
//                   sliver: SliverToBoxAdapter(child: _buildPrimaryActions()),
//                 ),
//                 SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
//                   sliver: SliverToBoxAdapter(child: _buildPersonas()),
//                 ),
//                 SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
//                   sliver: SliverToBoxAdapter(child: _buildTryAsking()),
//                 ),
//                 SliverPadding(
//                   padding: const EdgeInsets.fromLTRB(16, 22, 16, 120),
//                   sliver: SliverToBoxAdapter(child: _buildRecentChats()),
//                 ),
//               ],
//             ),
//             Positioned(
//               left: 12,
//               right: 12,
//               bottom: 10,
//               child: _buildBottomBar(),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildHeader() {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
//       child: Row(
//         children: [
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   'Hello there 👋',
//                   style: TextStyle(
//                     color: _muted,
//                     fontSize: 14,
//                     fontWeight: FontWeight.w500,
//                   ),
//                 ),
//                 const SizedBox(height: 3),
//                 const Text(
//                   'Yaarox AI',
//                   style: TextStyle(
//                     color: _text,
//                     fontSize: 30,
//                     fontWeight: FontWeight.w800,
//                     letterSpacing: -0.8,
//                   ),
//                 ),
//                 const SizedBox(height: 2),
//                 const Text(
//                   'Your assistant. Your companion.',
//                   style: TextStyle(
//                     color: _muted,
//                     fontSize: 14,
//                     fontWeight: FontWeight.w500,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           _roundIconButton(
//             icon: Icons.settings_outlined,
//             onTap: () => _showComingSoon('AI settings'),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildHero() {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(28),
//       child: Container(
//         height: 235,
//         decoration: BoxDecoration(
//           borderRadius: BorderRadius.circular(28),
//           gradient: const LinearGradient(
//             begin: Alignment.topLeft,
//             end: Alignment.bottomRight,
//             colors: [Color(0xFF111936), Color(0xFF100D2C), Color(0xFF0B1022)],
//           ),
//           border: Border.all(color: _border),
//           boxShadow: const [
//             BoxShadow(
//               color: Color(0x55000000),
//               blurRadius: 30,
//               offset: Offset(0, 16),
//             ),
//           ],
//         ),
//         child: Stack(
//           clipBehavior: Clip.hardEdge,
//           children: [
//             Positioned(
//               left: -80,
//               bottom: -90,
//               child: Container(
//                 width: 230,
//                 height: 230,
//                 decoration: const BoxDecoration(
//                   shape: BoxShape.circle,
//                   gradient: RadialGradient(
//                     colors: [Color(0x552F1A83), Color(0x000B1022)],
//                   ),
//                 ),
//               ),
//             ),
//             Positioned(
//               left: 18,
//               top: 20,
//               width: 190,
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Container(
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 10,
//                       vertical: 6,
//                     ),
//                     decoration: BoxDecoration(
//                       color: const Color(0x221B153F),
//                       borderRadius: BorderRadius.circular(99),
//                       border: Border.all(color: const Color(0x553E2C8D)),
//                     ),
//                     child: const Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Icon(Icons.auto_awesome, size: 13, color: _purple2),
//                         SizedBox(width: 5),
//                         Text(
//                           'AI ASSISTANT',
//                           style: TextStyle(
//                             color: _purple2,
//                             fontSize: 10,
//                             fontWeight: FontWeight.w800,
//                             letterSpacing: 1,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                   const SizedBox(height: 12),
//                   const Text(
//                     'Ask anything\nor just talk to me!',
//                     style: TextStyle(
//                       color: _text,
//                       fontSize: 22,
//                       height: 1.12,
//                       fontWeight: FontWeight.w800,
//                       letterSpacing: -0.5,
//                     ),
//                   ),
//                   const SizedBox(height: 10),
//                   const Text(
//                     'I can help you explore Yaarox, answer questions, or simply keep you company.',
//                     style: TextStyle(
//                       color: _muted,
//                       fontSize: 12.5,
//                       height: 1.4,
//                     ),
//                   ),
//                 ],
//               ),
//             ),

//             // The generated robot artwork already contains its own dark
//             // background and negative space. Keeping it clipped inside this
//             // right-side frame prevents it from increasing page width.
//             Positioned(
//               right: -54,
//               top: -5,
//               width: 290,
//               height: 250,
//               child: IgnorePointer(
//                 child: Image.asset(
//                   'assets/images/robot.png',
//                   fit: BoxFit.cover,
//                   alignment: Alignment.centerRight,
//                   filterQuality: FilterQuality.high,
//                   errorBuilder: (_, __, ___) {
//                     return const SizedBox.shrink();
//                   },
//                 ),
//               ),
//             ),

//             Positioned(right: 18, bottom: 16, child: _glowDot()),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildPrimaryActions() {
//     return Row(
//       children: [
//         Expanded(
//           child: _actionCard(
//             icon: Icons.auto_stories_rounded,
//             title: 'Ask about Yaarox',
//             subtitle: 'Learn how to use features',
//             onTap: _startChat,
//           ),
//         ),
//         const SizedBox(width: 10),
//         Expanded(
//           child: _actionCard(
//             icon: Icons.chat_bubble_rounded,
//             title: "Let's Talk",
//             subtitle: 'Chat about anything',
//             onTap: _startChat,
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildPersonas() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(
//           children: [
//             const Text(
//               'Choose your vibe',
//               style: TextStyle(
//                 color: _text,
//                 fontSize: 17,
//                 fontWeight: FontWeight.w800,
//               ),
//             ),
//             const Spacer(),
//             GestureDetector(
//               onTap: _openCompanions,
//               child: const Text(
//                 'See all  →',
//                 style: TextStyle(
//                   color: _purple2,
//                   fontSize: 12.5,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 11),
//         SizedBox(
//           height: 122,
//           child: ListView.separated(
//             scrollDirection: Axis.horizontal,
//             physics: const BouncingScrollPhysics(),
//             itemCount: _personas.length,
//             separatorBuilder: (_, __) => const SizedBox(width: 9),
//             itemBuilder: (context, index) {
//               final persona = _personas[index];
//               final selected = _selectedPersona == index;

//               return GestureDetector(
//                 onTap: () {
//                   setState(() => _selectedPersona = index);
//                 },
//                 child: AnimatedContainer(
//                   duration: const Duration(milliseconds: 220),
//                   curve: Curves.easeOut,
//                   width: 104,
//                   padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
//                   decoration: BoxDecoration(
//                     borderRadius: BorderRadius.circular(20),
//                     gradient: selected
//                         ? const LinearGradient(
//                             begin: Alignment.topLeft,
//                             end: Alignment.bottomRight,
//                             colors: [Color(0xFF261455), Color(0xFF120E2D)],
//                           )
//                         : const LinearGradient(
//                             colors: [Color(0xFF11182C), Color(0xFF0D1427)],
//                           ),
//                     border: Border.all(
//                       color: selected ? const Color(0xCCB55CFF) : _border,
//                       width: selected ? 1.2 : 1,
//                     ),
//                     boxShadow: selected
//                         ? const [
//                             BoxShadow(
//                               color: Color(0x553F13A5),
//                               blurRadius: 18,
//                               spreadRadius: 1,
//                             ),
//                           ]
//                         : null,
//                   ),
//                   child: Column(
//                     children: [
//                       Container(
//                         width: 43,
//                         height: 43,
//                         alignment: Alignment.center,
//                         decoration: BoxDecoration(
//                           shape: BoxShape.circle,
//                           color: selected
//                               ? const Color(0x332E1B68)
//                               : const Color(0xFF151D34),
//                         ),
//                         child: Text(
//                           persona.emoji,
//                           style: const TextStyle(fontSize: 22),
//                         ),
//                       ),
//                       const SizedBox(height: 7),
//                       Text(
//                         persona.name,
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                         style: const TextStyle(
//                           color: _text,
//                           fontSize: 11.5,
//                           fontWeight: FontWeight.w700,
//                         ),
//                       ),
//                       const SizedBox(height: 2),
//                       Text(
//                         persona.subtitle,
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                         style: const TextStyle(color: _muted, fontSize: 9.5),
//                       ),
//                     ],
//                   ),
//                 ),
//               );
//             },
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildTryAsking() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(
//           children: [
//             const Text(
//               'Try asking',
//               style: TextStyle(
//                 color: _text,
//                 fontSize: 17,
//                 fontWeight: FontWeight.w800,
//               ),
//             ),
//             const SizedBox(width: 6),
//             const Icon(Icons.refresh_rounded, size: 15, color: _muted),
//             const Spacer(),
//             GestureDetector(
//               onTap: _startChat,
//               child: const Text(
//                 'See all  →',
//                 style: TextStyle(
//                   color: _purple2,
//                   fontSize: 12.5,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 10),
//         ..._prompts.map(
//           (prompt) => Padding(
//             padding: const EdgeInsets.only(bottom: 8),
//             child: _promptTile(prompt),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildRecentChats() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(
//           children: [
//             const Text(
//               'Recent conversations',
//               style: TextStyle(
//                 color: _text,
//                 fontSize: 17,
//                 fontWeight: FontWeight.w800,
//               ),
//             ),
//             const Spacer(),
//             GestureDetector(
//               onTap: _startChat,
//               child: const Text(
//                 'See all  →',
//                 style: TextStyle(
//                   color: _purple2,
//                   fontSize: 12.5,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 10),
//         _recentTile(
//           emoji: '🤖',
//           title: 'Yaarox AI',
//           subtitle: 'Ask me anything about Yaarox...',
//           time: 'Now',
//         ),
//         const SizedBox(height: 8),
//         _recentTile(
//           emoji: '🤝',
//           title: 'Best Friend',
//           subtitle: 'Oye bhai, kya scene hai? 😎',
//           time: 'Yesterday',
//         ),
//       ],
//     );
//   }

//   Widget _buildBottomBar() {
//     return Container(
//       height: 72,
//       padding: const EdgeInsets.symmetric(horizontal: 8),
//       decoration: BoxDecoration(
//         color: const Color(0xEE0B1020),
//         borderRadius: BorderRadius.circular(25),
//         border: Border.all(color: const Color(0x442E3B67)),
//         boxShadow: const [
//           BoxShadow(
//             color: Color(0x88000000),
//             blurRadius: 28,
//             offset: Offset(0, 10),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           _navItem(0, Icons.home_outlined, 'Home'),
//           _navItem(1, Icons.forum_outlined, 'Chats'),
//           Expanded(
//             child: Center(
//               child: GestureDetector(
//                 onTap: _startChat,
//                 child: Container(
//                   width: 58,
//                   height: 58,
//                   decoration: const BoxDecoration(
//                     shape: BoxShape.circle,
//                     gradient: LinearGradient(
//                       begin: Alignment.topLeft,
//                       end: Alignment.bottomRight,
//                       colors: [Color(0xFF9D3FFF), Color(0xFFD45CFF)],
//                     ),
//                     boxShadow: [
//                       BoxShadow(
//                         color: Color(0x997C28FF),
//                         blurRadius: 22,
//                         spreadRadius: 1,
//                       ),
//                     ],
//                   ),
//                   child: const Icon(
//                     Icons.add_rounded,
//                     color: Colors.white,
//                     size: 38,
//                   ),
//                 ),
//               ),
//             ),
//           ),
//           _navItem(2, Icons.explore_outlined, 'Explore'),
//           _navItem(3, Icons.person_outline_rounded, 'Profile'),
//         ],
//       ),
//     );
//   }

//   Widget _navItem(int index, IconData icon, String label) {
//     return Expanded(
//       child: GestureDetector(
//         onTap: () => widget.onNavigate?.call(index),
//         behavior: HitTestBehavior.opaque,
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             Icon(icon, size: 22, color: const Color(0xFFA8B1D6)),
//             const SizedBox(height: 3),
//             Text(
//               label,
//               style: const TextStyle(
//                 color: Color(0xFFA8B1D6),
//                 fontSize: 9.5,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _actionCard({
//     required IconData icon,
//     required String title,
//     required String subtitle,
//     required VoidCallback onTap,
//   }) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         height: 104,
//         padding: const EdgeInsets.all(12),
//         decoration: BoxDecoration(
//           borderRadius: BorderRadius.circular(21),
//           gradient: const LinearGradient(
//             begin: Alignment.topLeft,
//             end: Alignment.bottomRight,
//             colors: [Color(0xFF141A32), Color(0xFF0D1428)],
//           ),
//           border: Border.all(color: _border),
//         ),
//         child: Row(
//           children: [
//             Container(
//               width: 42,
//               height: 42,
//               decoration: BoxDecoration(
//                 borderRadius: BorderRadius.circular(13),
//                 gradient: const LinearGradient(
//                   colors: [Color(0xFF6F31D9), Color(0xFFA44CFF)],
//                 ),
//                 boxShadow: const [
//                   BoxShadow(color: Color(0x553F14A0), blurRadius: 14),
//                 ],
//               ),
//               child: Icon(icon, color: Colors.white, size: 22),
//             ),
//             const SizedBox(width: 9),
//             Expanded(
//               child: Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     title,
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                     style: const TextStyle(
//                       color: _text,
//                       fontSize: 12,
//                       fontWeight: FontWeight.w800,
//                     ),
//                   ),
//                   const SizedBox(height: 4),
//                   Text(
//                     subtitle,
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                     style: const TextStyle(
//                       color: _muted,
//                       fontSize: 9.5,
//                       height: 1.2,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _promptTile(_Prompt prompt) {
//     return GestureDetector(
//       onTap: _startChat,
//       child: Container(
//         height: 51,
//         padding: const EdgeInsets.symmetric(horizontal: 14),
//         decoration: BoxDecoration(
//           color: _surface,
//           borderRadius: BorderRadius.circular(17),
//           border: Border.all(color: _border),
//         ),
//         child: Row(
//           children: [
//             Text(prompt.emoji, style: const TextStyle(fontSize: 17)),
//             const SizedBox(width: 11),
//             Expanded(
//               child: Text(
//                 prompt.text,
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//                 style: const TextStyle(
//                   color: Color(0xFFD8DDF5),
//                   fontSize: 12.5,
//                   fontWeight: FontWeight.w500,
//                 ),
//               ),
//             ),
//             const Icon(
//               Icons.chevron_right_rounded,
//               color: Color(0xFFA9B2D6),
//               size: 21,
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _recentTile({
//     required String emoji,
//     required String title,
//     required String subtitle,
//     required String time,
//   }) {
//     return GestureDetector(
//       onTap: _startChat,
//       child: Container(
//         padding: const EdgeInsets.all(12),
//         decoration: BoxDecoration(
//           color: _surface,
//           borderRadius: BorderRadius.circular(18),
//           border: Border.all(color: _border),
//         ),
//         child: Row(
//           children: [
//             Container(
//               width: 43,
//               height: 43,
//               alignment: Alignment.center,
//               decoration: BoxDecoration(
//                 shape: BoxShape.circle,
//                 color: const Color(0xFF171D36),
//                 border: Border.all(color: const Color(0x443C4B7D)),
//               ),
//               child: Text(emoji, style: const TextStyle(fontSize: 21)),
//             ),
//             const SizedBox(width: 11),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     title,
//                     style: const TextStyle(
//                       color: _text,
//                       fontSize: 12.5,
//                       fontWeight: FontWeight.w800,
//                     ),
//                   ),
//                   const SizedBox(height: 3),
//                   Text(
//                     subtitle,
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                     style: const TextStyle(color: _muted, fontSize: 10.5),
//                   ),
//                 ],
//               ),
//             ),
//             Text(
//               time,
//               style: const TextStyle(color: Color(0xFF7F88AA), fontSize: 9.5),
//             ),
//             const SizedBox(width: 3),
//             const Icon(
//               Icons.chevron_right_rounded,
//               color: Color(0xFF8D97BD),
//               size: 20,
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _roundIconButton({
//     required IconData icon,
//     required VoidCallback onTap,
//   }) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         width: 48,
//         height: 48,
//         decoration: BoxDecoration(
//           color: const Color(0x6610192E),
//           borderRadius: BorderRadius.circular(17),
//           border: Border.all(color: _border),
//         ),
//         child: Icon(icon, color: _text, size: 22),
//       ),
//     );
//   }

//   Widget _glowDot() {
//     return Container(
//       width: 9,
//       height: 9,
//       decoration: const BoxDecoration(
//         shape: BoxShape.circle,
//         color: _purple2,
//         boxShadow: [
//           BoxShadow(color: Color(0xAA9E4FFF), blurRadius: 14, spreadRadius: 3),
//         ],
//       ),
//     );
//   }
// }

// class _AmbientBackground extends StatelessWidget {
//   const _AmbientBackground();

//   @override
//   Widget build(BuildContext context) {
//     return IgnorePointer(
//       child: Stack(
//         children: [
//           Positioned(
//             top: -110,
//             right: -95,
//             child: Container(
//               width: 290,
//               height: 290,
//               decoration: const BoxDecoration(
//                 shape: BoxShape.circle,
//                 gradient: RadialGradient(
//                   colors: [Color(0x593B1C83), Color(0x00060A18)],
//                 ),
//               ),
//             ),
//           ),
//           Positioned(
//             bottom: -130,
//             left: -100,
//             child: Container(
//               width: 300,
//               height: 300,
//               decoration: const BoxDecoration(
//                 shape: BoxShape.circle,
//                 gradient: RadialGradient(
//                   colors: [Color(0x40261B68), Color(0x00060A18)],
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _Persona {
//   final String emoji;
//   final String name;
//   final String subtitle;

//   const _Persona(this.emoji, this.name, this.subtitle);
// }

// class _Prompt {
//   final String emoji;
//   final String text;

//   const _Prompt(this.emoji, this.text);
// }
