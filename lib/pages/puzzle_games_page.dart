import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../providers/language_provider.dart';

// Import your game files
import 'puzzles/bridge_game.dart';
import 'puzzles/code_breaker_game.dart';
import 'puzzles/hanoi_game.dart';
import 'puzzles/jumping_frogs_game.dart';
import 'puzzles/memory_game.dart';
import 'puzzles/river_crossing_game.dart';
import 'puzzles/safecracker_game.dart';
import 'puzzles/water_jug_game.dart';

class PuzzleGamesPage extends StatefulWidget {
  const PuzzleGamesPage({super.key});

  @override
  State<PuzzleGamesPage> createState() => _PuzzleGamesPageState();
}

class _PuzzleGamesPageState extends State<PuzzleGamesPage> with TickerProviderStateMixin {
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

  // Responsive Breakpoints
  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    String currentLang = lp.currentLocale.languageCode;

    final List<Map<String, dynamic>> games = [
      {'name': 'Memory Game', 'icon': Icons.flip, 'color': Colors.green, 'page': MemoryGame(language: currentLang)},
      {'name': 'Tower of Hanoi', 'icon': Icons.stacked_bar_chart, 'color': Colors.purple, 'page': HanoiGame(language: currentLang)},
      {'name': 'Code Breaker', 'icon': Icons.lock_open, 'color': Colors.redAccent, 'page': CodeBreakerGame(language: currentLang)},
      {'name': 'Bridge Crossing', 'icon': Icons.directions_walk, 'color': Colors.brown, 'page': BridgeGame(language: currentLang)},
      {'name': 'River Crossing', 'icon': Icons.water, 'color': Colors.blue, 'page': RiverCrossingGame(language: currentLang)},
      {'name': 'Jumping dots', 'icon': Icons.keyboard_double_arrow_right_rounded, 'color': Colors.teal, 'page': DotJumpingGame(language: currentLang)},
      {'name': 'Water Jugs', 'icon': Icons.local_drink, 'color': Colors.indigo, 'page': WaterJugGame(language: currentLang)},
      {'name': 'Safecracker', 'icon': Icons.security, 'color': Colors.orange, 'page': SafeCrackerGame(language: currentLang)},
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
          lp.translate('puzzle'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
      ),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: GridView.builder(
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
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => game['page']),
        );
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
                        blurRadius: 10,
                        spreadRadius: 1,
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
                  "PLAY NOW",
                  style: TextStyle(
                    fontSize: 10, 
                    fontWeight: FontWeight.w900,
                    color: (game['color'] as Color).withOpacity(0.7),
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

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              top: 100 + (_pulseController.value * 30),
              right: -50,
              child: _buildOrb(250, Colors.blue.withOpacity(0.1)),
            ),
            Positioned(
              bottom: 150 + (_pulseController.value * 20),
              left: -50,
              child: _buildOrb(200, Colors.purple.withOpacity(0.1)),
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