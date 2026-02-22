import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'dart:ui';
import '../../services/mathlabservice.dart'; // Ensure path is correct

class EquationSolverGame extends StatefulWidget {
  final String language;
  const EquationSolverGame({super.key, required this.language});

  @override
  State<EquationSolverGame> createState() => _EquationSolverGameState();
}

class _EquationSolverGameState extends State<EquationSolverGame> with TickerProviderStateMixin {
  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();
  late AnimationController _pulseController;

  int _score = 0;
  int _timeLeft = 60;
  bool _isGameActive = false;
  Timer? _timer;

  String _equationText = "";
  int _correctX = 0;
  String _feedback = "";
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
      _feedback = "";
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
    int level = (_score ~/ 60) + 1; 
    int x = _random.nextInt(5 + level) + 1; 
    int a = _random.nextInt(3 + level) + 2; 
    int b = _random.nextInt(10 * level) + 1; 
    int type = _random.nextInt(2); 
    int c;

    setState(() {
      if (type == 0) {
        c = (a * x) + b;
        _equationText = "${a}x + $b = $c";
      } else {
        c = (a * x) - b;
        _equationText = "${a}x - $b = $c";
      }
      _correctX = x;
      _controller.clear();
    });
  }

  void _checkAnswer(String value) {
    if (value.isEmpty) return;
    int? userAns = int.tryParse(value);

    if (userAns == _correctX) {
      setState(() {
        _score += 15;
        _feedback = "CORRECT!";
        _feedbackColor = Colors.greenAccent;
      });
      _generateEquation();
    } else {
      setState(() {
        _feedback = "KEEP GOING";
        _feedbackColor = Colors.amber.withOpacity(0.5);
      });
    }
  }

  // UPDATED: Saves only if it's the best record
  void _endGame() async {
    _timer?.cancel();
    setState(() => _isGameActive = false);
    
    // Save locally using the service logic (new > current)
    await MathLabService.saveHighScore('equations', _score);
    
    _showResultDialog();
  }

  void _showResultDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => FutureBuilder<int>(
        future: MathLabService.getHighScore('equations'),
        builder: (context, snapshot) {
          int bestRecord = snapshot.data ?? 0;
          bool isNewBest = _score >= bestRecord && _score > 0;

          return AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isNewBest ? "NEW RECORD!" : "Mission Complete",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isNewBest ? Colors.amber : Colors.white, 
                fontWeight: FontWeight.bold
              )
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Equations Solved Score", style: TextStyle(color: Colors.white54, fontSize: 13)),
                const SizedBox(height: 5),
                Text("$_score", style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.workspace_premium, color: Colors.amber, size: 18),
                      const SizedBox(width: 8),
                      Text("Best: $bestRecord", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () { Navigator.pop(context); _startGame(); }, child: const Text("RETRY", style: TextStyle(color: Colors.amber))),
              TextButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: const Text("EXIT", style: TextStyle(color: Colors.redAccent))),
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
          _buildStatChip(Icons.timer, "$_timeLeft s", Colors.orangeAccent),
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
          const Icon(Icons.functions_rounded, size: 80, color: Colors.amber),
          const SizedBox(height: 20),
          const Text("EQUATION MASTER", style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          const Text("Solve for X as fast as possible!", style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: _startGame,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: const Text("INITIALIZE", style: TextStyle(fontWeight: FontWeight.bold)),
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
          Text(_feedback, style: TextStyle(color: _feedbackColor, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          const SizedBox(height: 10),
          Text(_equationText, style: const TextStyle(color: Colors.white, fontSize: 50, fontWeight: FontWeight.w900, letterSpacing: 2, fontFamily: 'monospace')),
          const SizedBox(height: 40),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.amberAccent, fontSize: 45, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: "X = ?",
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.05)),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.amber.withOpacity(0.3))),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.amber, width: 2)),
            ),
            onChanged: _checkAnswer,
          ),
          const SizedBox(height: 20),
          const Text("Enter the value of X", style: TextStyle(color: Colors.white30, fontSize: 12)),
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
              left: -50,
              child: _buildOrb(250, Colors.amber.withOpacity(0.05 * _pulseController.value)),
            ),
            Positioned(
              bottom: 100,
              right: -50,
              child: _buildOrb(300, Colors.orange.withOpacity(0.05 * (1 - _pulseController.value))),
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