import 'package:flutter/material.dart';
import 'dart:math';

class CodeBreakerGame extends StatefulWidget {
  final String language;
  const CodeBreakerGame({super.key, required this.language});

  @override
  State<CodeBreakerGame> createState() => _CodeBreakerGameState();
}

class _CodeBreakerGameState extends State<CodeBreakerGame> {
  // Constants
  final List<Color> _palette = [
    Colors.redAccent,
    Colors.blueAccent,
    Colors.greenAccent,
    Colors.orangeAccent,
    Colors.purpleAccent,
    Colors.cyanAccent,
  ];

  // Game State
  List<Color> _secretCode = [];
  List<Color> _currentGuess = [];
  List<Map<String, dynamic>> _history = []; 
  int _maxTurns = 10;
  bool _isGameActive = true;
  final ScrollController _scrollController = ScrollController();

  // --- TRANSLATIONS ---
  String getLabel(String key) {
    bool isKu = widget.language == 'ku';
    Map<String, String> labels = {
      // Titles
      'title': isKu ? 'کۆدی نهێنی' : 'THE VAULT',
      'subtitle': isKu ? 'کۆدی ڕەنگەکان بدۆزەرەوە' : 'Crack the color code',
      
      // Actions
      'clear': isKu ? 'پاککردنەوە' : 'CLEAR',
      'unlock': isKu ? 'کرانەوە' : 'UNLOCK',
      'win': isKu ? 'سەرکەوتن!' : 'ACCESS GRANTED',
      'lose': isKu ? 'دۆڕان' : 'ACCESS DENIED',
      'secret': isKu ? 'کۆدەکە ئەمە بوو:' : 'Secret Code:',
      'play_again': isKu ? 'دیسان یاریکردن' : 'REBOOT SYSTEM',
      'exit': isKu ? 'دەرچوون' : 'EXIT',
      'rule_error': isKu ? 'تکایە ٤ ڕەنگ هەڵبژێرە' : 'Select 4 colors first',

      // Instructions (Guidance)
      'how_to_play': isKu ? 'چۆنیەتی یاریکردن' : 'MISSION BRIEFING',
      'rule_1': isKu ? '١. کۆدی نهێنی ٤ ڕەنگی بدۆزەرەوە.' : '1. Guess the 4-color secret code.',
      'rule_2': isKu ? '٢. ڕەنگەکان دەکرێت دووبارە بن.' : '2. Colors CAN be repeated.',
      'rule_3': isKu ? '٣. تۆ ١٠ هەوڵت هەیە.' : '3. You have 10 attempts.',
      'legend_green': isKu ? 'سەوز: ڕەنگی ڕاست، شوێنی ڕاست.' : 'Green: Correct Color & Position.',
      'legend_white': isKu ? 'سپی: ڕەنگی ڕاست، شوێنی هەڵە.' : 'White: Correct Color, Wrong Position.',
      'start_btn': isKu ? 'دەستپێکردن' : 'START MISSION',
    };
    return labels[key] ?? key;
  }

  @override
  void initState() {
    super.initState();
    _initGame();
    // Show instructions when game starts
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  void _initGame() {
    setState(() {
      _currentGuess = [];
      _history = [];
      _isGameActive = true;
      
      final rng = Random();
      _secretCode = List.generate(4, (_) => _palette[rng.nextInt(_palette.length)]);
    });
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1f2833),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: Colors.cyanAccent, width: 2)
        ),
        title: Text(
          getLabel('how_to_play'), 
          style: const TextStyle(color: Colors.cyanAccent, fontFamily: 'Courier', fontWeight: FontWeight.bold)
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(getLabel('rule_1'), style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            Text(getLabel('rule_2'), style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            Text(getLabel('rule_3'), style: const TextStyle(color: Colors.white)),
            const Divider(color: Colors.grey, height: 20),
            Row(children: [
              _buildPeg(Colors.greenAccent),
              const SizedBox(width: 10),
              Expanded(child: Text(getLabel('legend_green'), style: const TextStyle(color: Colors.greenAccent))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _buildPeg(Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(getLabel('legend_white'), style: const TextStyle(color: Colors.white))),
            ]),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: Text(getLabel('start_btn'), style: const TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  // --- LOGIC ---

  void _addColor(Color color) {
    if (!_isGameActive || _currentGuess.length >= 4) return;
    setState(() {
      _currentGuess.add(color);
    });
  }

  void _removeColor(int index) {
    if (!_isGameActive) return;
    setState(() {
      _currentGuess.removeAt(index);
    });
  }

  void _clearInput() {
    if (!_isGameActive) return;
    setState(() {
      _currentGuess.clear();
    });
  }

  void _submitGuess() {
    if (!_isGameActive) return;
    if (_currentGuess.length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(getLabel('rule_error')), backgroundColor: Colors.red),
      );
      return;
    }

    int exact = 0;
    int close = 0;
    
    List<Color?> tempSecret = List.from(_secretCode);
    List<Color?> tempGuess = List.from(_currentGuess);

    // 1. Exact Matches
    for (int i = 0; i < 4; i++) {
      if (tempGuess[i] == tempSecret[i]) {
        exact++;
        tempSecret[i] = null;
        tempGuess[i] = null;
      }
    }

    // 2. Close Matches
    for (int i = 0; i < 4; i++) {
      if (tempGuess[i] != null) {
        int index = tempSecret.indexOf(tempGuess[i]);
        if (index != -1) {
          close++;
          tempSecret[index] = null;
        }
      }
    }

    setState(() {
      _history.add({
        'guess': List<Color>.from(_currentGuess),
        'exact': exact,
        'close': close,
      });
      
      _currentGuess.clear();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });

      if (exact == 4) {
        _endGame(true);
      } else if (_history.length >= _maxTurns) {
        _endGame(false);
      }
    });
  }

  void _endGame(bool won) {
    setState(() => _isGameActive = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0b0c10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: won ? Colors.greenAccent : Colors.redAccent, width: 2),
        ),
        title: Text(
          won ? getLabel('win') : getLabel('lose'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: won ? Colors.greenAccent : Colors.redAccent,
            fontFamily: 'Courier',
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(getLabel('secret'), style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _secretCode.map((c) => Container(
                margin: const EdgeInsets.all(4),
                width: 30, height: 30,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: c.withOpacity(0.6), blurRadius: 8)],
                ),
              )).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () { Navigator.pop(ctx); Navigator.pop(context); },
            child: Text(getLabel('exit'), style: const TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); _initGame(); },
            style: ElevatedButton.styleFrom(backgroundColor: won ? Colors.greenAccent : Colors.redAccent),
            child: Text(getLabel('play_again'), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- UI COMPONENTS ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0b0c10), 
      appBar: AppBar(
        backgroundColor: const Color(0xFF1f2833),
        title: Text(getLabel('title'), style: const TextStyle(fontFamily: 'Courier', fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.cyanAccent),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Colors.cyanAccent),
            onPressed: _showInstructions,
          )
        ],
      ),
      body: Column(
        children: [
          // 1. GAME BOARD
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                border: Border.all(color: const Color(0xFF333333)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(10),
                itemCount: _history.length,
                itemBuilder: (ctx, i) {
                  final item = _history[i];
                  return _buildHistoryRow(i + 1, item['guess'], item['exact'], item['close']);
                },
              ),
            ),
          ),

          // 2. INPUT AREA
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFF1f2833),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, -5))],
            ),
            child: Column(
              children: [
                // Current Guess
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    Color? c = index < _currentGuess.length ? _currentGuess[index] : null;
                    return GestureDetector(
                      onTap: () => _removeColor(index),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        width: 50, height: 50,
                        decoration: BoxDecoration(
                          color: c ?? const Color(0xFF0b0c10),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white24, width: 2),
                          boxShadow: c != null ? [BoxShadow(color: c.withOpacity(0.5), blurRadius: 10)] : [],
                        ),
                      ),
                    );
                  }),
                ),
                
                const SizedBox(height: 20),

                // Palette
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: _palette.map((c) => GestureDetector(
                    onTap: () => _addColor(c),
                    child: Container(
                      width: 45, height: 45,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.black, width: 1),
                      ),
                    ),
                  )).toList(),
                ),

                const SizedBox(height: 20),

                // Actions
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _clearInput,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade800,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        child: Text(getLabel('clear'), style: const TextStyle(color: Colors.white)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submitGuess,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.cyanAccent,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        child: Text(getLabel('unlock'), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryRow(int turn, List<Color> guess, int exact, int close) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Colors.cyanAccent, width: 3)),
      ),
      child: Row(
        children: [
          Text("#$turn", style: const TextStyle(color: Colors.grey, fontFamily: 'Courier')),
          const SizedBox(width: 15),
          // Slots
          ...guess.map((c) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 25, height: 25,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          )),
          const Spacer(),
          // Feedback
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(4)),
            child: Row(
              children: [
                if (exact > 0) ...List.generate(exact, (_) => _buildPeg(Colors.greenAccent)),
                if (close > 0) ...List.generate(close, (_) => _buildPeg(Colors.white)),
                if (exact == 0 && close == 0) const Icon(Icons.close, color: Colors.grey, size: 14),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPeg(Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      width: 10, height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}