import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'dart:ui';
import '../../services/mathlabservice.dart'; // Ensure path is correct

class GeometryQuizGame extends StatefulWidget {
  final String language;
  const GeometryQuizGame({super.key, required this.language});

  @override
  State<GeometryQuizGame> createState() => _GeometryQuizGameState();
}

class _GeometryQuizGameState extends State<GeometryQuizGame> with TickerProviderStateMixin {
  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();
  late AnimationController _pulseController;

  int _score = 0;
  int _timeLeft = 60;
  bool _isGameActive = false;
  Timer? _timer;

  String _questionText = "";
  int _correctAnswer = 0;
  String _currentShape = "Rectangle"; 
  int _valA = 0;
  int _valB = 0;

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
    });
    _generateProblem();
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

  void _generateProblem() {
    int type = _random.nextInt(3); 
    _valA = _random.nextInt(10) + 3;
    _valB = _random.nextInt(10) + 3;

    setState(() {
      if (type == 0) {
        _currentShape = "Rectangle";
        _questionText = "CALCULATE AREA";
        _correctAnswer = _valA * _valB;
      } else if (type == 1) {
        _currentShape = "Square";
        _valB = _valA; 
        _questionText = "CALCULATE PERIMETER";
        _correctAnswer = _valA * 4;
      } else {
        _currentShape = "Triangle";
        int angleA = _random.nextInt(80) + 20;
        int angleB = _random.nextInt(60) + 20;
        _valA = angleA;
        _valB = angleB;
        _questionText = "FIND MISSING ANGLE";
        _correctAnswer = 180 - (angleA + angleB);
      }
      _controller.clear();
    });
  }

  void _checkAnswer(String value) {
    if (value.isEmpty) return;
    if (int.tryParse(value) == _correctAnswer) {
      setState(() => _score += 20);
      _generateProblem();
    }
  }

  // UPDATED: Saves the score only if it is the best record
  void _endGame() async {
    _timer?.cancel();
    setState(() => _isGameActive = false);
    
    // Save locally via service (logic handles: new > current)
    await MathLabService.saveHighScore('geometry', _score);
    
    _showResult();
  }

  void _showResult() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => FutureBuilder<int>(
        future: MathLabService.getHighScore('geometry'),
        builder: (context, snapshot) {
          int bestRecord = snapshot.data ?? 0;
          bool isNewBest = _score >= bestRecord && _score > 0;

          return AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isNewBest ? "NEW BEST SCAN!" : "Scan Complete",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isNewBest ? Colors.lightGreenAccent : Colors.white, 
                fontWeight: FontWeight.bold
              )
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Scan Accuracy Score", style: TextStyle(color: Colors.white54, fontSize: 13)),
                const SizedBox(height: 5),
                Text("$_score", style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.lightGreenAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.leaderboard, color: Colors.lightGreenAccent, size: 18),
                      const SizedBox(width: 8),
                      Text("Best: $bestRecord", style: const TextStyle(color: Colors.lightGreenAccent, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () { Navigator.pop(c); _startGame(); }, 
                child: const Text("RETRY", style: TextStyle(color: Colors.lightGreenAccent))
              ),
              TextButton(
                onPressed: () { Navigator.pop(c); Navigator.pop(context); }, 
                child: const Text("EXIT", style: TextStyle(color: Colors.redAccent))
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
                Expanded(child: _isGameActive ? _buildGameUI() : _buildStartUI()),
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
          _buildStatChip(Icons.architecture, _score.toString(), Colors.lightGreenAccent),
          _buildStatChip(Icons.timer_outlined, "$_timeLeft s", Colors.cyanAccent),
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

  Widget _buildStartUI() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.change_history_rounded, size: 80, color: Colors.lightGreenAccent),
          const SizedBox(height: 20),
          const Text("GEOMETRY LAB", style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const Text("Analyze shapes and dimensions", style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 40),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.lightGreenAccent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            onPressed: _startGame,
            child: const Text("START SCANNER", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameUI() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(_questionText, style: const TextStyle(color: Colors.lightGreenAccent, fontWeight: FontWeight.bold, letterSpacing: 2)),
        const SizedBox(height: 40),
        _drawShape(),
        const SizedBox(height: 40),
        SizedBox(
          width: 180,
          child: TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.lightGreenAccent, fontSize: 40, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: "?",
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.1)),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.lightGreenAccent.withOpacity(0.3))),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.lightGreenAccent, width: 2)),
            ),
            onChanged: _checkAnswer,
          ),
        ),
      ],
    );
  }

  Widget _drawShape() {
    return Container(
      height: 220,
      width: 220,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        border: Border.all(color: Colors.lightGreenAccent.withOpacity(0.2), width: 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_currentShape == "Rectangle") ...[
            const Icon(Icons.rectangle_outlined, size: 140, color: Colors.lightGreenAccent),
            Positioned(top: 25, child: _shapeLabel("$_valA")),
            Positioned(right: 20, child: _shapeLabel("$_valB")),
          ] else if (_currentShape == "Square") ...[
            const Icon(Icons.check_box_outline_blank, size: 120, color: Colors.lightGreenAccent),
            Positioned(bottom: 25, child: _shapeLabel("side: $_valA")),
          ] else ...[
            const Icon(Icons.change_history, size: 140, color: Colors.lightGreenAccent),
            Positioned(bottom: 50, left: 45, child: _shapeLabel("$_valA°", small: true)),
            Positioned(bottom: 50, right: 45, child: _shapeLabel("$_valB°", small: true)),
            const Positioned(top: 65, child: Text("?", style: TextStyle(color: Colors.lightGreenAccent, fontSize: 24, fontWeight: FontWeight.bold))),
          ]
        ],
      ),
    );
  }

  Widget _shapeLabel(String text, {bool small = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(color: Colors.white, fontSize: small ? 12 : 16, fontWeight: FontWeight.bold)),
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
              child: _buildOrb(280, Colors.lightGreenAccent.withOpacity(0.05 * _pulseController.value)),
            ),
            Positioned(
              bottom: 50,
              left: -50,
              child: _buildOrb(220, Colors.cyanAccent.withOpacity(0.05 * (1 - _pulseController.value))),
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
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [color, Colors.transparent])),
    );
  }
}