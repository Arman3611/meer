import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import 'dart:ui';
import '../../providers/language_provider.dart';

class RiverCrossingGame extends StatefulWidget {
  final String language;
  const RiverCrossingGame({super.key, required this.language});

  @override
  State<RiverCrossingGame> createState() => _RiverCrossingGameState();
}

class Item {
  final String id;
  final String emoji;
  final String name;
  String position; // 'left', 'right', 'boat'

  Item(this.id, this.emoji, this.name, {this.position = 'left'});
}

class _RiverCrossingGameState extends State<RiverCrossingGame> with TickerProviderStateMixin {
  List<Item> items = [];
  bool isBoatLeft = true;
  int moves = 0;
  bool isGameActive = true;
  String message = "";

  late AnimationController _waveController;
  late AnimationController _boatBobController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    
    _boatBobController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _initGame();
    // This triggers the "Guide" automatically when the page loads
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  @override
  void dispose() {
    _waveController.dispose();
    _boatBobController.dispose();
    super.dispose();
  }

  void _initGame() {
    setState(() {
      items = [
        Item('farmer', '👨‍🌾', 'Farmer'),
        Item('wolf', '🐺', 'Wolf'),
        Item('goat', '🐐', 'Goat'),
        Item('cabbage', '🥬', 'Cabbage'),
      ];
      isBoatLeft = true;
      moves = 0;
      isGameActive = true;
      message = "";
    });
  }

  // ============ CORE LOGIC ============

  void _onItemTap(Item item) {
    if (!isGameActive) return;
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    setState(() {
      if (item.position == 'boat') {
        item.position = isBoatLeft ? 'left' : 'right';
      } else {
        String currentBank = isBoatLeft ? 'left' : 'right';
        if (item.position != currentBank) {
          _showMessage(lp.translate('boat_wrong_side'));
          return;
        }

        int itemsInBoat = items.where((i) => i.position == 'boat').length;
        if (itemsInBoat >= 2) {
          _showMessage(lp.translate('boat_full'));
          return;
        }
        item.position = 'boat';
      }
      _checkGameStatus();
    });
  }

  void _rowBoat() {
    if (!isGameActive) return;
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    bool isFarmerInBoat = items.any((i) => i.id == 'farmer' && i.position == 'boat');

    if (!isFarmerInBoat) {
      _showMessage(lp.translate('need_farmer_to_row') ?? "Farmer must be in boat to row!");
      return;
    }

    setState(() {
      isBoatLeft = !isBoatLeft;
      moves++;
      _checkGameStatus();
    });
  }

  void _checkGameStatus() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    bool allOnRight = items.every((i) => i.position == 'right');
    if (allOnRight) {
      _showWinDialog(lp);
      return;
    }

    String unsafeBank = isBoatLeft ? 'right' : 'left';
    List<String> unsafeItems = items
        .where((i) => i.position == unsafeBank)
        .map((i) => i.id)
        .toList();

    if (unsafeItems.contains('farmer')) return;

    if (unsafeItems.contains('wolf') && unsafeItems.contains('goat')) {
      _gameOver(lp.translate('wolf_ate_goat'), lp);
    } else if (unsafeItems.contains('goat') && unsafeItems.contains('cabbage')) {
      _gameOver(lp.translate('goat_ate_cabbage'), lp);
    }
  }

  // ============ DIALOGS (THE GUIDANCE) ============

  void _showInstructions() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);
    showDialog(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1F3A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(lp.translate('how_to_play'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInstructionRow(Icons.help_center_rounded, lp.translate('river_obj'), Colors.blueAccent),
              _buildInstructionRow(Icons.person_rounded, lp.translate('river_rule_1'), Colors.orangeAccent),
              _buildInstructionRow(Icons.warning_rounded, lp.translate('river_rule_2'), Colors.redAccent),
              _buildInstructionRow(Icons.restaurant_rounded, lp.translate('river_rule_3'), Colors.greenAccent),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(lp.translate('start_btn'), style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructionRow(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13))),
        ],
      ),
    );
  }

  void _gameOver(String reason, LanguageProvider lp) {
    setState(() => isGameActive = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F3A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(lp.translate('game_over'), style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
        content: Text(reason, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); _initGame(); }, child: Text(lp.translate('try_again'))),
        ],
      ),
    );
  }

  void _showWinDialog(LanguageProvider lp) {
    setState(() => isGameActive = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F3A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(lp.translate('success'), style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
        content: Text("${lp.translate('completed_in')} $moves ${lp.translate('moves_suffix')}", style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); _initGame(); }, child: Text(lp.translate('play_again'))),
        ],
      ),
    );
  }

  // ============ UI RENDERING ============

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    double screenWidth = MediaQuery.of(context).size.width;
    double boatLeftPos = isBoatLeft ? screenWidth * 0.15 : screenWidth * 0.50;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF0A0E27)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(lp),
                _buildMovesCounter(lp),
                Expanded(
                  child: Stack(
                    children: [
                      _buildWaves(),
                      _buildBanks(),
                      _buildBoat(boatLeftPos),
                    ],
                  ),
                ),
                _buildControls(lp),
              ],
            ),
          ),
          if (message.isNotEmpty) _buildToastMessage(),
        ],
      ),
    );
  }

  Widget _buildHeader(LanguageProvider lp) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
            onPressed: () => Navigator.pop(context),
          ),
          Text(lp.translate('river_title').toUpperCase(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2)),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, color: Colors.cyanAccent),
            onPressed: _showInstructions,
          ),
        ],
      ),
    );
  }

  Widget _buildMovesCounter(LanguageProvider lp) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Text("${lp.translate('moves_label')}: $moves", style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildBanks() {
    return Stack(
      children: [
        Positioned(
          left: 0, top: 0, bottom: 0, width: 80,
          child: Container(
            decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.green.shade900, Colors.green.shade800])),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: _buildItemsForLocation('left')),
          ),
        ),
        Positioned(
          right: 0, top: 0, bottom: 0, width: 80,
          child: Container(
            decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.brown.shade900, Colors.brown.shade800])),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: _buildItemsForLocation('right')),
          ),
        ),
      ],
    );
  }

  Widget _buildBoat(double leftPos) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOutBack,
      left: leftPos,
      bottom: MediaQuery.of(context).size.height * 0.2,
      child: AnimatedBuilder(
        animation: _boatBobController,
        builder: (context, child) {
          return Transform.translate(offset: Offset(0, _boatBobController.value * 6), child: child);
        },
        child: Container(
          width: 150,
          height: 60,
          decoration: BoxDecoration(
            color: const Color(0xFF5D4037),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
            border: Border.all(color: const Color(0xFF3E2723), width: 3),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: _buildItemsForLocation('boat')),
        ),
      ),
    );
  }

  List<Widget> _buildItemsForLocation(String loc) {
    return items.where((i) => i.position == loc).map((item) {
      bool isFarmer = item.id == 'farmer';
      return GestureDetector(
        onTap: () => _onItemTap(item),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: 50, height: 50,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            shape: BoxShape.circle,
            border: Border.all(color: isFarmer ? Colors.amberAccent : Colors.white24, width: isFarmer ? 2 : 1),
          ),
          alignment: Alignment.center,
          child: Text(item.emoji, style: const TextStyle(fontSize: 24)),
        ),
      );
    }).toList();
  }

  Widget _buildControls(LanguageProvider lp) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 40, left: 24, right: 24),
      child: Row(
        children: [
          Expanded(child: ElevatedButton.icon(onPressed: _initGame, icon: const Icon(Icons.refresh_rounded), label: Text(lp.translate('reset_game')))),
          const SizedBox(width: 16),
          Expanded(flex: 2, child: ElevatedButton.icon(onPressed: _rowBoat, icon: const Icon(Icons.sailing_rounded), label: Text(lp.translate('row_boat')), style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent.shade700))),
        ],
      ),
    );
  }

  Widget _buildToastMessage() {
    return Positioned(
      top: 150, left: 50, right: 50,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(16),
            color: Colors.redAccent.withOpacity(0.8),
            child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }

  Widget _buildWaves() => AnimatedBuilder(
    animation: _waveController,
    builder: (context, child) => CustomPaint(painter: WavePainter(_waveController.value), child: Container()),
  );

  void _showMessage(String msg) {
    setState(() => message = msg);
    Future.delayed(const Duration(seconds: 2), () { if (mounted) setState(() => message = ""); });
  }
}

class WavePainter extends CustomPainter {
  final double animationValue;
  WavePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.cyanAccent.withOpacity(0.05)..style = PaintingStyle.fill;
    final path = Path();
    for(int i=0; i<3; i++) {
      double yOffset = size.height * 0.7 + (i * 30);
      path.moveTo(0, yOffset);
      for (double x = 0; x <= size.width; x++) {
        path.lineTo(x, yOffset + math.sin((x/size.width * 2 * math.pi) + (animationValue * 2 * math.pi) + i) * 12);
      }
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.close();
      canvas.drawPath(path, paint);
      path.reset();
    }
  }
  @override bool shouldRepaint(covariant WavePainter oldDelegate) => true;
}