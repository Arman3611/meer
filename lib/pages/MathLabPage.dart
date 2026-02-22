import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:xezani/services/MathLabService.dart';
import 'dart:ui';
import '../providers/language_provider.dart';

// Game Page Imports
import 'math/mental_arithmetic.dart';
import 'math/equation_solver.dart';
import 'math/geometry_quiz.dart';
import 'math/number_sequences.dart';

class MathLabPage extends StatefulWidget {
  const MathLabPage({super.key});

  @override
  State<MathLabPage> createState() => _MathLabPageState();
}

class _MathLabPageState extends State<MathLabPage> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  final String _myId = FirebaseAuth.instance.currentUser?.uid ?? "";
  bool _isSyncing = true; // Added to track initial data download

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);
    
    // --- NEW: Initial Sync on Page Load ---
    _initialSync();
  }

  // Fetches scores from Firestore so the cards show the correct user's data
  Future<void> _initialSync() async {
    await MathLabService.syncGlobalToLocal();
    if (mounted) {
      setState(() {
        _isSyncing = false;
      });
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;

  void _showGlobalRankDialog(BuildContext context, LanguageProvider lp) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF131930),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titlePadding: const EdgeInsets.only(top: 20, left: 24),
        title: Row(
          children: [
            const Icon(Icons.stars_rounded, color: Colors.amber, size: 28),
            const SizedBox(width: 12),
            Text(
              lp.translate('global_top_3'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('math_leaderboard')
                .orderBy('totalScore', descending: true)
                .limit(3)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(height: 150, child: Center(child: CircularProgressIndicator(color: Colors.amber)));
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.leaderboard_outlined, color: Colors.white24, size: 50),
                      const SizedBox(height: 10),
                      Text(
                        lp.translate('no_records_yet') ?? "No global records yet.\nBe the first!",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white54),
                      ),
                    ],
                  ),
                );
              }

              var docs = snapshot.data!.docs;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(color: Colors.white10, height: 30),
                  ...docs.asMap().entries.map((entry) {
                    int index = entry.key;
                    var data = entry.value.data() as Map<String, dynamic>;
                    String userId = entry.value.id;
                    bool isMe = userId == _myId;

                    Color rankColor = index == 0 
                        ? const Color(0xFFFFD700) 
                        : (index == 1 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32));

                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isMe ? rankColor.withOpacity(0.15) : Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: isMe ? rankColor : Colors.transparent, width: 1),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: rankColor,
                          radius: 16,
                          child: Text("${index + 1}", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 13)),
                        ),
                        title: Text(data['username'] ?? "Player", style: TextStyle(color: isMe ? rankColor : Colors.white, fontWeight: FontWeight.bold)),
                        trailing: Text("${data['totalScore']}", style: TextStyle(color: rankColor, fontWeight: FontWeight.w900, fontSize: 16)),
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 10),
                  _buildMyGlobalStats(lp),
                ],
              );
            },
          ),
        ),
        actions: [
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(lp.translate('close').toUpperCase(), style: const TextStyle(color: Colors.white38, letterSpacing: 1.2, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyGlobalStats(LanguageProvider lp) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('math_leaderboard').doc(_myId).get(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox();
        var data = snapshot.data!.data() as Map<String, dynamic>;
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.cyan.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.cyan.withOpacity(0.3))
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(lp.translate('your_best') ?? "Your Best", style: const TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold)),
              Text("${data['totalScore']} pts", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    String currentLang = lp.currentLocale.languageCode;

    final List<Map<String, dynamic>> mathGames = [
      {'key': 'mental', 'name': lp.translate('mental_math'), 'icon': Icons.calculate_rounded, 'color': Colors.cyan, 'page': MentalArithmeticGame(language: currentLang)},
      {'key': 'equations', 'name': lp.translate('equation_master'), 'icon': Icons.functions_rounded, 'color': Colors.amber, 'page': EquationSolverGame(language: currentLang)},
      {'key': 'geometry', 'name': lp.translate('geometry_dash'), 'icon': Icons.change_history_rounded, 'color': Colors.lightGreenAccent, 'page': GeometryQuizGame(language: currentLang)},
      {'key': 'sequences', 'name': lp.translate('number_sequences'), 'icon': Icons.reorder_rounded, 'color': Colors.pinkAccent, 'page': NumberSequenceGame(language: currentLang)},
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
        title: Text(lp.translate('math_lab'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        actions: [
          IconButton(
            icon: const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 28),
            onPressed: () => _showGlobalRankDialog(context, lp),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: _isSyncing 
            ? const Center(child: CircularProgressIndicator(color: Colors.cyan)) // Show spinner while loading
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(lp),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: mathGames.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _isMobile(context) ? 2 : 4,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.85,
                      ),
                      itemBuilder: (context, index) => _buildMathGameCard(context, mathGames[index]),
                    ),
                  ),
                ],
              ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(LanguageProvider lp) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 10),
      child: Text(lp.translate('choose_your_challenge'), style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildMathGameCard(BuildContext context, Map<String, dynamic> game) {
    return GestureDetector(
      onTap: () {
        if (game['page'] != null) {
          Navigator.push(context, MaterialPageRoute(builder: (context) => game['page'])).then((_) {
            // Re-sync after playing to make sure local matches cloud
             _initialSync();
          });
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withOpacity(0.1), width: 1)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: (game['color'] as Color).withOpacity(0.15), shape: BoxShape.circle),
                  child: Icon(game['icon'], size: 35, color: game['color']),
                ),
                const SizedBox(height: 12),
                Text(game['name'], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                FutureBuilder<int>(
                  future: MathLabService.getHighScore(game['key']),
                  builder: (context, snapshot) {
                    int highScore = snapshot.data ?? 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: (game['color'] as Color).withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: (game['color'] as Color).withOpacity(0.3))),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.emoji_events_outlined, size: 12, color: game['color']),
                          const SizedBox(width: 4),
                          Text("$highScore", style: TextStyle(color: game['color'], fontSize: 12, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    );
                  },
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
            Positioned(top: -50 + (_pulseController.value * 20), left: -50, child: _buildOrb(300, Colors.cyan.withOpacity(0.08))),
            Positioned(bottom: 100 + (_pulseController.value * 40), right: -100, child: _buildOrb(400, Colors.indigo.withOpacity(0.08))),
          ],
        );
      },
    );
  }

  Widget _buildOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [color, Colors.transparent])),
    );
  }
}