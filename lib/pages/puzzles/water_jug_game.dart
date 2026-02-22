import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math';
import '../../providers/language_provider.dart';

class WaterJugGame extends StatefulWidget {
  final String language;
  const WaterJugGame({super.key, required this.language});

  @override
  State<WaterJugGame> createState() => _WaterJugGameState();
}

class _WaterJugGameState extends State<WaterJugGame> with TickerProviderStateMixin {
  int jug3 = 0;
  final int max3 = 3;

  int jug5 = 0;
  final int max5 = 5;

  int moves = 0;
  bool isGameActive = true;

  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _resetGame();

    // --- SHOW INSTRUCTIONS ON START ---
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  void _resetGame() {
    setState(() {
      jug3 = 0;
      jug5 = 0;
      moves = 0;
      isGameActive = true;
    });
  }

  // --- INSTRUCTIONS DIALOG ---
  void _showInstructions() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: Colors.cyanAccent),
            const SizedBox(width: 10),
            Text(lp.translate('how_to_play'), style: const TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRule(Icons.flag, lp.translate('water_obj'), Colors.greenAccent),
            const SizedBox(height: 15),
            _buildRule(Icons.looks_one, lp.translate('water_rule_1'), Colors.white70),
            const SizedBox(height: 10),
            _buildRule(Icons.water_drop, lp.translate('water_rule_2'), Colors.blueAccent),
            const SizedBox(height: 10),
            _buildRule(Icons.science, lp.translate('water_rule_3'), Colors.orangeAccent),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: Text(lp.translate('start_btn')),
          )
        ],
      ),
    );
  }

  Widget _buildRule(IconData icon, String text, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4))),
      ],
    );
  }

  // --- LOGIC ---

  void _fillJug(int capacity) {
    if (!isGameActive) return;
    setState(() {
      if (capacity == 3) jug3 = max3;
      if (capacity == 5) jug5 = max5;
      moves++;
      _checkWin();
    });
  }

  void _emptyJug(int capacity) {
    if (!isGameActive) return;
    setState(() {
      if (capacity == 3) jug3 = 0;
      if (capacity == 5) jug5 = 0;
      moves++;
    });
  }

  void _pour(String direction) {
    if (!isGameActive) return;

    setState(() {
      int amountToPour = 0;

      if (direction == '3to5') {
        if (jug3 > 0 && jug5 < max5) {
          int spaceIn5 = max5 - jug5;
          amountToPour = min(jug3, spaceIn5);
          jug3 -= amountToPour;
          jug5 += amountToPour;
          moves++;
        }
      } else {
        if (jug5 > 0 && jug3 < max3) {
          int spaceIn3 = max3 - jug3;
          amountToPour = min(jug5, spaceIn3);
          jug5 -= amountToPour;
          jug3 += amountToPour;
          moves++;
        }
      }
      _checkWin();
    });
  }

  void _checkWin() {
    if (jug5 == 4) {
      setState(() => isGameActive = false);
      _showWinDialog();
    }
  }

  void _showWinDialog() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Icon(Icons.water_drop, color: Colors.cyanAccent, size: 60),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              lp.translate('success'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
            ),
            const SizedBox(height: 10),
            Text(
              lp.translate('success_water'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 10),
             Text(
              "${lp.translate('moves_label')}: $moves",
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(lp.translate('exit'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _resetGame();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: Text(lp.translate('play_again')),
          ),
        ],
      ),
    );
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(lp.translate('water_title')),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        titleTextStyle: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 22),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Colors.white70),
            onPressed: _showInstructions,
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020111), Color(0xFF191621)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHUD(lp),
              const Spacer(),
              
              // JUGS ROW
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildJugUI(3, jug3, max3, lp),
                    const SizedBox(width: 25),
                    _buildJugUI(5, jug5, max5, lp),
                  ],
                ),
              ),

              const SizedBox(height: 40),
              
              // CONTROLS
              _buildTransferControls(lp),
              
              const Spacer(),
              
              // RESET
               Padding(
                padding: const EdgeInsets.only(bottom: 30),
                child: ElevatedButton.icon(
                  onPressed: _resetGame,
                  icon: const Icon(Icons.refresh),
                  label: Text(lp.translate('reset_game')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white10,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHUD(LanguageProvider lp) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 25),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.cyan.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: Colors.cyan.withOpacity(0.1), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.flag, color: Colors.greenAccent),
              const SizedBox(width: 10),
              Text(
                "${lp.translate('goal_label')}: 4L",
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            "${lp.translate('moves_label')}: $moves",
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildJugUI(int capacity, int currentAmount, int maxAmount, LanguageProvider lp) {
    // Height Calculation
    double height = 120.0 + (capacity * 25.0);
    double fillPercent = currentAmount / maxAmount;

    return Column(
      children: [
        // Liter Text
        Text(
          "$currentAmount L", 
          style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 20, shadows: [Shadow(color: Colors.cyan, blurRadius: 10)])
        ),
        const SizedBox(height: 10),
        
        // The Glass Jug Container
        Container(
          width: 110,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20), top: Radius.circular(5)),
            border: Border.all(color: Colors.white30, width: 2),
            boxShadow: [BoxShadow(color: Colors.white10, blurRadius: 5, spreadRadius: 1)],
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Liquid with Wave
              ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeInOutCubic,
                  height: height * fillPercent,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: WavePainter(_waveController, color: Colors.cyanAccent.withOpacity(0.6)),
                  ),
                ),
              ),
              
              // Measurement Lines
              ...List.generate(maxAmount, (index) {
                return Positioned(
                  bottom: (height / maxAmount) * (index + 1),
                  right: 0,
                  child: Container(
                    width: 15,
                    height: 1,
                    color: Colors.white54,
                  ),
                );
              }),
            ],
          ),
        ),
        
        const SizedBox(height: 15),
        
        // Buttons
        Text("$capacity L", style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          children: [
            _actionBtn(Icons.water, Colors.greenAccent, () => _fillJug(capacity)),
            const SizedBox(width: 15),
            _actionBtn(Icons.delete_outline, Colors.redAccent, () => _emptyJug(capacity)),
          ],
        )
      ],
    );
  }

  Widget _actionBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }

  Widget _buildTransferControls(LanguageProvider lp) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _transferButton("3L -> 5L", Icons.arrow_forward, () => _pour('3to5')),
        const SizedBox(width: 25),
        _transferButton("5L -> 3L", Icons.arrow_back, () => _pour('5to3')),
      ],
    );
  }

  Widget _transferButton(String text, IconData icon, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white),
      label: Text(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orange.shade900,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 5,
      ),
    );
  }
}

// Custom Painter for Liquid Wave Effect
class WavePainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;

  WavePainter(this.animation, {required this.color}) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path();

    final y = 10.0; // Wave height offset from top
    path.moveTo(0, y);

    for (double i = 0; i <= size.width; i++) {
      path.lineTo(
        i,
        y + sin((i / size.width * 2 * pi) + (animation.value * 2 * pi)) * 3,
      );
    }

    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}