import 'package:flutter/material.dart';
import 'dart:async';

class MemoryGame extends StatefulWidget {
  final String language;
  const MemoryGame({super.key, required this.language});

  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<MemoryGame> {
  // Game Stats
  int moves = 0;
  int pairsFound = 0;
  int timeElapsed = 0;
  Timer? _timer;

  // Game State
  List<String> cards = [];
  List<bool> cardFlips = [];
  List<bool> cardMatched = [];
  int? firstFlippedIndex;
  bool isProcessing = false;

  // Card Icons
  final List<String> _cardIcons = [
    '🔥', '💧', '⚡', '🍀', '🌙', '⭐', '💎', '🧬'
  ];

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ---------------- GAME SETUP ----------------

  void _initGame() {
    _timer?.cancel();

    setState(() {
      moves = 0;
      pairsFound = 0;
      timeElapsed = 0;
      firstFlippedIndex = null;
      isProcessing = false;

      cards = [..._cardIcons, ..._cardIcons]..shuffle();
      cardFlips = List.filled(16, false);
      cardMatched = List.filled(16, false);
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => timeElapsed++);
      }
    });
  }

  // ---------------- GAME LOGIC ----------------

  void _onCardTap(int index) {
    if (isProcessing || cardFlips[index] || cardMatched[index]) return;

    // Flip logic
    setState(() => cardFlips[index] = true);

    if (firstFlippedIndex == null) {
      firstFlippedIndex = index;
    } else {
      moves++;
      isProcessing = true;
      _checkMatch(firstFlippedIndex!, index);
      firstFlippedIndex = null;
    }
  }

  void _checkMatch(int index1, int index2) {
    if (cards[index1] == cards[index2]) {
      setState(() {
        cardMatched[index1] = true;
        cardMatched[index2] = true;
        pairsFound++;
        isProcessing = false;
      });

      if (pairsFound == 8) {
        _timer?.cancel();
        _showWinDialog();
      }
    } else {
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() {
            cardFlips[index1] = false;
            cardFlips[index2] = false;
            isProcessing = false;
          });
        }
      });
    }
  }

  // ---------------- UI ----------------

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        title: const Icon(Icons.emoji_events, color: Colors.amber, size: 60),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.language == 'ku' ? "نایابە!" : "Excellent!",
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.greenAccent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "${widget.language == 'ku' ? "کات" : "Time"}: $timeElapsed s",
              style: const TextStyle(color: Colors.white),
            ),
            Text(
              "${widget.language == 'ku' ? "جوڵەکان" : "Moves"}: $moves",
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text("Exit", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _initGame();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
            ),
            child: const Text("Play Again"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(widget.language == 'ku' ? "یاری بیرەوەری" : "Memory Match"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        titleTextStyle: const TextStyle(
          color: Colors.amber,
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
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
              _buildHUD(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: GridView.builder(
                    itemCount: 16,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemBuilder: (_, index) => _buildCard(index),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 30),
                child: ElevatedButton.icon(
                  onPressed: _initGame,
                  icon: const Icon(Icons.refresh),
                  label: const Text("RESET GAME"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white10,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- WIDGETS ----------------

  Widget _buildHUD() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 25),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            const Icon(Icons.timer, color: Colors.blueAccent),
            const SizedBox(width: 8),
            Text(
              "$timeElapsed s",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ]),
          Row(children: [
            const Icon(Icons.touch_app, color: Colors.orangeAccent),
            const SizedBox(width: 8),
            Text(
              "$moves",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildCard(int index) {
    bool isFlipped = cardFlips[index] || cardMatched[index];
    bool isMatched = cardMatched[index];

    return GestureDetector(
      onTap: () => _onCardTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        // FIX: Changed from easeInOutBack to easeInOut to prevent negative shadow values
        curve: Curves.easeInOut, 
        decoration: BoxDecoration(
          color: isFlipped
              ? (isMatched ? Colors.green.withOpacity(0.2) : Colors.white)
              : Colors.white10,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isFlipped
                ? (isMatched ? Colors.greenAccent : Colors.white)
                : Colors.white24,
            width: 2,
          ),
          boxShadow: isFlipped
              ? [
                  BoxShadow(
                    color: (isMatched ? Colors.green : Colors.white).withOpacity(0.3),
                    blurRadius: 10, // This stays positive now!
                  )
                ]
              : [],
        ),
        child: Center(
          child: isFlipped
              ? Text(cards[index], style: const TextStyle(fontSize: 32))
              : const Icon(Icons.question_mark, color: Colors.white24, size: 24),
        ),
      ),
    );
  }
}