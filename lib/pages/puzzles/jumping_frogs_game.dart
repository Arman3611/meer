import 'package:flutter/material.dart';

class DotJumpingGame extends StatefulWidget {
  final String language;
  const DotJumpingGame({super.key, required this.language});

  @override
  State<DotJumpingGame> createState() => _DotJumpingGameState();
}

class _DotJumpingGameState extends State<DotJumpingGame> with TickerProviderStateMixin {
  List<String?> board = [];
  int moves = 0;
  bool isGameActive = true;
  String message = "";

  // Animations
  late AnimationController _pulseController;

  // --- TRANSLATIONS ---
  String getLabel(String key) {
    bool isKu = widget.language == 'ku';
    Map<String, String> labels = {
      'title': isKu ? 'بازدانی خاڵەکان' : 'Dot Jumping',
      'goal': isKu ? 'ئامانج: جێگۆڕکێ' : 'GOAL: SWAP SIDES',
      'moves': isKu ? 'جوڵەکان' : 'Moves',
      'reset': isKu ? 'دیسان' : 'RESET',
      'win_title': isKu ? 'سەرکەوتوو!' : 'PUZZLE SOLVED!',
      'play_again': isKu ? 'دیسان یاریکردن' : 'Play Again',
      'stuck': isKu ? 'گیرت خوارد! دیسان دەستپێبکەوە.' : 'Stuck! Try again.',
      'invalid': isKu ? 'ناتوانێت باز بدات!' : "Can't jump there!",
      'how_to': isKu ? 'چۆنیەتی یاریکردن' : 'HOW TO PLAY',
      'rule1': isKu ? 'خاڵی سوور بۆ ڕاست دەچێت.' : 'Red Dots move Right.',
      'rule2': isKu ? 'خاڵی شین بۆ چەپ دەچێت.' : 'Blue Dots move Left.',
      'rule3': isKu ? 'دەتوانن ١ هەنگاو بڕۆن یان باز بەسەر ١ خاڵدا بدەن.' : 'Slide 1 step or Jump over 1 dot.',
      'start': isKu ? 'دەستپێکردن' : 'START',
    };
    return labels[key] ?? key;
  }

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
    _initGame();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _initGame() {
    setState(() {
      board = ['R', 'R', 'R', null, 'B', 'B', 'B'];
      moves = 0;
      isGameActive = true;
      message = "";
    });
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E28),
        title: Text(getLabel('how_to'), style: const TextStyle(color: Colors.cyanAccent)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRuleRow("🔴", getLabel('rule1')),
            const SizedBox(height: 10),
            _buildRuleRow("🔵", getLabel('rule2')),
            const SizedBox(height: 10),
            _buildRuleRow("⚡", getLabel('rule3')),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: Text(getLabel('start')),
          )
        ],
      ),
    );
  }

  Widget _buildRuleRow(String icon, String text) {
    return Row(children: [Text(icon, style: const TextStyle(fontSize: 20)), const SizedBox(width: 10), Expanded(child: Text(text, style: const TextStyle(color: Colors.white70)))]);
  }

  // --- LOGIC ---

  void _onDotTap(int index) {
    if (!isGameActive) return;
    
    String? type = board[index];
    if (type == null) return; 

    int targetIndex = -1;

    if (type == 'R') {
      if (index + 1 < 7 && board[index + 1] == null) targetIndex = index + 1;
      else if (index + 2 < 7 && board[index + 2] == null) targetIndex = index + 2;
    } else {
      if (index - 1 >= 0 && board[index - 1] == null) targetIndex = index - 1;
      else if (index - 2 >= 0 && board[index - 2] == null) targetIndex = index - 2;
    }

    if (targetIndex != -1) {
      setState(() {
        board[targetIndex] = type;
        board[index] = null;
        moves++;
      });
      _checkWin();
    } else {
      _showMessage(getLabel('invalid'));
    }
  }

  void _checkWin() {
    List<String?> goal = ['B', 'B', 'B', null, 'R', 'R', 'R'];
    bool won = true;
    for (int i = 0; i < 7; i++) {
      if (board[i] != goal[i]) {
        won = false;
        break;
      }
    }

    if (won) {
      _showWinDialog();
    } else {
      _checkStuck();
    }
  }

  void _checkStuck() {
    bool canMove = false;
    for (int i = 0; i < 7; i++) {
      String? type = board[i];
      if (type == 'R') {
        if ((i + 1 < 7 && board[i + 1] == null) || (i + 2 < 7 && board[i + 2] == null)) {
          canMove = true;
          break;
        }
      } else if (type == 'B') {
        if ((i - 1 >= 0 && board[i - 1] == null) || (i - 2 >= 0 && board[i - 2] == null)) {
          canMove = true;
          break;
        }
      }
    }

    if (!canMove) {
      _showMessage(getLabel('stuck'));
    }
  }

  void _showWinDialog() {
    setState(() => isGameActive = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E28),
        title: const Icon(Icons.emoji_events, color: Colors.amber, size: 60),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(getLabel('win_title'), style: const TextStyle(color: Colors.greenAccent, fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text("${getLabel('moves')}: $moves", style: const TextStyle(color: Colors.white70)),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); _initGame(); },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent, foregroundColor: Colors.black),
            child: Text(getLabel('play_again')),
          ),
        ],
      ),
    );
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, textAlign: TextAlign.center), backgroundColor: Colors.redAccent, duration: const Duration(milliseconds: 800))
    );
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(getLabel('title')),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Colors.white),
            onPressed: _showInstructions,
          )
        ],
        titleTextStyle: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 22),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          // FIX: Use LayoutBuilder to handle screen size dynamically
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween, // Distributes space evenly without Spacer() overflow
                    children: [
                      // Goal Area
                      Container(
                        margin: const EdgeInsets.all(20),
                        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 25),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          children: [
                            Text(getLabel('goal'), style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                            const SizedBox(height: 10),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text("🔵🔵🔵", style: TextStyle(fontSize: 24)),
                                Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.swap_horiz, color: Colors.white30)),
                                Text("🔴🔴🔴", style: TextStyle(fontSize: 24)),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // MAIN BOARD
                      LayoutBuilder(
                        builder: (context, boardConstraints) {
                          double totalWidth = boardConstraints.maxWidth;
                          double slotSize = (totalWidth - 40) / 7; // 7 slots
                          
                          return Container(
                            height: slotSize + 20,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: List.generate(7, (index) => _buildSlot(index, slotSize)),
                            ),
                          );
                        },
                      ),

                      // Bottom Stats
                      Padding(
                        padding: const EdgeInsets.only(bottom: 40, top: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white10,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Text(
                                "${getLabel('moves')}: $moves",
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 20),
                            ElevatedButton.icon(
                              onPressed: _initGame,
                              icon: const Icon(Icons.refresh, size: 20),
                              label: Text(getLabel('reset')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orangeAccent,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          ),
        ),
      ),
    );
  }

  Widget _buildSlot(int index, double size) {
    String? dot = board[index];
    
    return GestureDetector(
      onTap: () => _onDotTap(index),
      child: Container(
        width: size - 5,
        height: size - 5,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white12),
          boxShadow: [
            if (dot != null) BoxShadow(color: (dot == 'R' ? Colors.red : Colors.blue).withOpacity(0.3), blurRadius: 10, spreadRadius: 1)
          ]
        ),
        alignment: Alignment.center,
        child: dot == null 
          ? null 
          : AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                return Transform.scale(
                  scale: 1.0 + (_pulseController.value * 0.05),
                  child: Text(
                    dot == 'R' ? "🔴" : "🔵",
                    style: TextStyle(fontSize: size * 0.5), // Responsive font size
                  ),
                );
              },
            ),
      ),
    );
  }
}