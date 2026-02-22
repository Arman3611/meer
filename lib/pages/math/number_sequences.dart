import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'dart:ui';
import '../../services/mathlabservice.dart'; // Ensure the path matches your project structure

class NumberSequenceGame extends StatefulWidget {
  final String language;
  const NumberSequenceGame({super.key, required this.language});

  @override
  State<NumberSequenceGame> createState() => _NumberSequenceGameState();
}

class _NumberSequenceGameState extends State<NumberSequenceGame> with TickerProviderStateMixin {
  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();
  late AnimationController _pulseController;

  int _score = 0;
  int _timeLeft = 60;
  bool _isGameActive = false;
  Timer? _timer;

  List<int> _sequence = [];
  int _correctAnswer = 0;
  int _missingIndex = 0;
  String _feedback = "";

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
      _feedback = "";
    });
    _generateSequence();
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

  void _generateSequence() {
    int type = _random.nextInt(4); // 0: Linear, 1: Mult, 2: Squares, 3: Fibonacci
    int start = _random.nextInt(10) + 1;
    int step = _random.nextInt(5) + 2;
    _sequence = [];

    if (type == 0) {
      for (int i = 0; i < 5; i++) _sequence.add(start + (i * step));
    } else if (type == 1) {
      int mult = _random.nextInt(2) + 2;
      for (int i = 0; i < 5; i++) _sequence.add(start * pow(mult, i).toInt());
    } else if (type == 2) {
      int offset = _random.nextInt(4) + 1;
      for (int i = 0; i < 5; i++) _sequence.add(pow(i + offset, 2).toInt());
    } else {
      _sequence.add(start);
      _sequence.add(start + step);
      for (int i = 2; i < 5; i++) _sequence.add(_sequence[i - 1] + _sequence[i - 2]);
    }

    _missingIndex = _random.nextInt(2) + 3; 
    _correctAnswer = _sequence[_missingIndex];
    _controller.clear();
    setState(() {});
  }

  void _checkAnswer(String value) {
    if (value.isEmpty) return;
    if (int.tryParse(value) == _correctAnswer) {
      setState(() {
        _score += 25;
        _feedback = "PATTERN DECODED";
      });
      _generateSequence();
    }
  }

  // UPDATED: Save logic to ensure only the highest score is kept
  void _endGame() async {
    _timer?.cancel();
    setState(() => _isGameActive = false);
    
    // Save to SharedPreferences via your service
    await MathLabService.saveHighScore('sequences', _score);
    
    _showResult();
  }

  void _showResult() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => FutureBuilder<int>(
        future: MathLabService.getHighScore('sequences'),
        builder: (context, snapshot) {
          int bestRecord = snapshot.data ?? 0;
          bool isNewBest = _score >= bestRecord && _score > 0;

          return AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isNewBest ? "NEW BEST RANK!" : "Analysis Complete",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isNewBest ? Colors.pinkAccent : Colors.white, 
                fontWeight: FontWeight.bold
              )
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Sequence Analysis Score", style: TextStyle(color: Colors.white54, fontSize: 13)),
                const SizedBox(height: 5),
                Text("$_score", style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.pinkAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_graph, color: Colors.pinkAccent, size: 18),
                      const SizedBox(width: 8),
                      Text("Best: $bestRecord", style: const TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () { Navigator.pop(c); _startGame(); }, child: const Text("RETRY", style: TextStyle(color: Colors.pinkAccent))),
              TextButton(onPressed: () { Navigator.pop(c); Navigator.pop(context); }, child: const Text("EXIT", style: TextStyle(color: Colors.redAccent))),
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
          _buildStatChip(Icons.psychology, _score.toString(), Colors.pinkAccent),
          _buildStatChip(Icons.timer_outlined, "$_timeLeft s", Colors.orangeAccent),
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
          const Icon(Icons.reorder_rounded, size: 80, color: Colors.pinkAccent),
          const SizedBox(height: 20),
          const Text("SEQUENCE LAB", style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const Text("Identify the numerical pattern", style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 40),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.pinkAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            onPressed: _startGame,
            child: const Text("START ANALYSIS", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameUI() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(_feedback, style: const TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        const SizedBox(height: 20),
        const Text("FIND THE MISSING LINK", style: TextStyle(color: Colors.white38, fontSize: 12, letterSpacing: 2)),
        const SizedBox(height: 30),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_sequence.length, (index) {
              bool isMissing = index == _missingIndex;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 60,
                height: 70,
                decoration: BoxDecoration(
                  color: isMissing ? Colors.pinkAccent.withOpacity(0.1) : Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: isMissing ? Colors.pinkAccent : Colors.white12, width: isMissing ? 2 : 1),
                ),
                alignment: Alignment.center,
                child: Text(
                  isMissing ? "?" : "${_sequence[index]}",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isMissing ? Colors.pinkAccent : Colors.white,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 60),
        SizedBox(
          width: 180,
          child: TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.pinkAccent, fontSize: 45, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: "???",
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.05)),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.pinkAccent.withOpacity(0.3))),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.pinkAccent, width: 2)),
            ),
            onChanged: _checkAnswer,
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              top: 100,
              left: -40,
              child: _buildOrb(260, Colors.pinkAccent.withOpacity(0.06 * _pulseController.value)),
            ),
            Positioned(
              bottom: -20,
              right: -40,
              child: _buildOrb(300, Colors.purpleAccent.withOpacity(0.04 * (1 - _pulseController.value))),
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