import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'dart:ui';
import '../../services/mathlabservice.dart'; // Ensure this import path is correct

class MentalArithmeticGame extends StatefulWidget {
  final String language;
  const MentalArithmeticGame({super.key, required this.language});

  @override
  State<MentalArithmeticGame> createState() => _MentalArithmeticGameState();
}

class _MentalArithmeticGameState extends State<MentalArithmeticGame> with TickerProviderStateMixin {
  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();
  late AnimationController _pulseController;

  int _score = 0;
  int _timeLeft = 60;
  bool _isGameActive = false;
  Timer? _timer;

  String _equation = "";
  int _correctAnswer = 0;
  String _feedbackMessage = "";
  Color _feedbackColor = Colors.white;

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
    _timer?.cancel();
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _startGame() {
    setState(() {
      _score = 0;
      _timeLeft = 60;
      _isGameActive = true;
      _feedbackMessage = "";
    });
    _generateEquation();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        _endGame();
      }
    });
  }

  void _generateEquation() {
    int level = (_score ~/ 50) + 1; // Difficulty increases based on score
    int a = _random.nextInt(10 * level) + 2;
    int b = _random.nextInt(10 * level) + 2;
    int type = _random.nextInt(3);

    setState(() {
      if (type == 0) {
        _equation = "$a + $b";
        _correctAnswer = a + b;
      } else if (type == 1) {
        int maxVal = max(a, b);
        int minVal = min(a, b);
        _equation = "$maxVal - $minVal";
        _correctAnswer = maxVal - minVal;
      } else {
        int multA = _random.nextInt(5 + level) + 2;
        int multB = _random.nextInt(5 + level) + 2;
        _equation = "$multA × $multB";
        _correctAnswer = multA * multB;
      }
      _controller.clear();
    });
  }

  void _checkAnswer(String value) {
    if (value.isEmpty) return;
    int? userAns = int.tryParse(value);

    if (userAns == _correctAnswer) {
      setState(() {
        _score += 10;
        _feedbackMessage = "+10";
        _feedbackColor = Colors.greenAccent;
      });
      _generateEquation();
    } else {
      setState(() {
        _feedbackMessage = "!";
        _feedbackColor = Colors.redAccent;
      });
    }
  }

  // UPDATED: Saves the score only if it's the best record
  void _endGame() async {
    _timer?.cancel();
    setState(() => _isGameActive = false);
    
    // This method in your MathLabService handles the "if (score > current)" check
    await MathLabService.saveHighScore('mental', _score);
    
    _showGameOverDialog();
  }

  void _showGameOverDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => FutureBuilder<int>(
        future: MathLabService.getHighScore('mental'),
        builder: (context, snapshot) {
          int bestRecord = snapshot.data ?? 0;
          bool isNewBest = _score >= bestRecord && _score > 0;

          return AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isNewBest ? "NEW RECORD!" : "Time's Up!",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isNewBest ? Colors.amber : Colors.white, 
                fontWeight: FontWeight.bold
              )
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Your Score", style: TextStyle(color: Colors.white54, fontSize: 14)),
                Text("$_score", style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)),
                const Divider(color: Colors.white10, height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.emoji_events, color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Text("Best Record: $bestRecord", style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () { Navigator.pop(context); _startGame(); },
                child: const Text("RETRY", style: TextStyle(color: Colors.cyan)),
              ),
              TextButton(
                onPressed: () { Navigator.pop(context); Navigator.pop(context); },
                child: const Text("EXIT", style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          );
        }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: Column(
              children: [
                _buildAppBar(),
                Expanded(child: _isGameActive ? _buildGameInterface() : _buildStartMenu()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          _buildStatChip(Icons.stars, _score.toString(), Colors.amber),
          _buildStatChip(Icons.timer, "$_timeLeft s", Colors.cyan),
        ],
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStartMenu() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.calculate_rounded, size: 80, color: Colors.cyan),
          const SizedBox(height: 20),
          const Text("MENTAL MATH", style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const Text("How fast can you calculate?", style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: _startGame,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: const Text("START MISSION", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameInterface() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(_feedbackMessage, style: TextStyle(color: _feedbackColor, fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(_equation, style: const TextStyle(color: Colors.white, fontSize: 60, fontWeight: FontWeight.w900, letterSpacing: 2)),
          const SizedBox(height: 40),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.cyanAccent, fontSize: 40, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: "?",
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.1)),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.cyan.withOpacity(0.3))),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.cyan, width: 2)),
            ),
            onChanged: _checkAnswer,
          ),
          const SizedBox(height: 20),
          const Text("Type the result above", style: TextStyle(color: Colors.white30, fontSize: 12)),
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
              top: -50,
              right: -50,
              child: _buildOrb(250, Colors.cyan.withOpacity(0.05 * _pulseController.value)),
            ),
            Positioned(
              bottom: 50,
              left: -50,
              child: _buildOrb(200, Colors.purpleAccent.withOpacity(0.05 * (1 - _pulseController.value))),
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
        gradient: RadialGradient(colors: [color, Colors.transparent])
      ),
    );
  }
}