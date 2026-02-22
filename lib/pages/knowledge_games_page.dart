import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import 'package:xezani/pages/knowledge/football_trivia_page.dart';
import 'package:xezani/pages/knowledge/islamic_trivia_page.dart';
import 'package:xezani/pages/knowledge/science_trivia_page.dart';
import 'package:xezani/pages/knowledge/world_geography_page.dart';
import '../providers/language_provider.dart';

class KnowledgeGamesPage extends StatefulWidget {
  const KnowledgeGamesPage({super.key});

  @override
  State<KnowledgeGamesPage> createState() => _KnowledgeGamesPageState();
}

class _KnowledgeGamesPageState extends State<KnowledgeGamesPage> with TickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    String currentLang = lp.currentLocale.languageCode; 

    final List<Map<String, dynamic>> games = [
      {
        'name': lp.translate('islamic_quiz'),
        'icon': Icons.mosque_rounded,
        'color': const Color(0xFF00BFA5), // Vibrant Teal
        'page': IslamicTriviaPage(language: currentLang)
      },
      {
        'name': lp.translate('world_geo'),
        'icon': Icons.public_rounded,
        'color': Colors.blueAccent,
        'page': WorldGeographyPage(language: currentLang)
      },
      {
        'name': lp.translate('science_quiz'),
        'icon': Icons.science_rounded, 
        'color': Colors.purpleAccent,
        'page': ScienceTriviaPage(language: currentLang)
      },
      {
        'name': lp.translate('football_quiz'),
        'icon': Icons.sports_soccer_rounded, 
        'color': Colors.greenAccent,
        'page': FootballTriviaPage(language: currentLang)
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          lp.translate('knowledge'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
      ),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: games.isEmpty 
                ? _buildEmptyState(lp) 
                : GridView.builder(
                    padding: const EdgeInsets.all(20),
                    physics: const BouncingScrollPhysics(),
                    itemCount: games.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _isMobile(context) ? 2 : 4,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 0.9,
                    ),
                    itemBuilder: (context, index) {
                      return _buildGameCard(context, games[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameCard(BuildContext context, Map<String, dynamic> game) {
    return GestureDetector(
      onTap: () {
        if (game['page'] != null) {
          Navigator.push(context, MaterialPageRoute(builder: (context) => game['page']));
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (game['color'] as Color).withOpacity(0.15),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (game['color'] as Color).withOpacity(0.2),
                        blurRadius: 12,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                  child: Icon(game['icon'], size: 32, color: game['color']),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    game['name'],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "START QUIZ",
                  style: TextStyle(
                    fontSize: 10, 
                    fontWeight: FontWeight.w900,
                    color: (game['color'] as Color).withOpacity(0.8),
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(LanguageProvider lp) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_motion_rounded, size: 60, color: Colors.white10),
          const SizedBox(height: 16),
          Text(
            "Coming Soon", 
            style: TextStyle(fontSize: 18, color: Colors.white24, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              top: 150 + (_pulseController.value * 40),
              right: -50,
              child: _buildOrb(300, Colors.blue.withOpacity(0.1)),
            ),
            Positioned(
              bottom: 100,
              left: -50,
              child: _buildOrb(250, Colors.purple.withOpacity(0.1)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, Colors.transparent]),
      ),
    );
  }
}