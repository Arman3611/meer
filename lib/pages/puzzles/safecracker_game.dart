import 'package:flutter/material.dart';

class SafeCrackerGame extends StatefulWidget {
  final String language;
  const SafeCrackerGame({super.key, required this.language});

  @override
  State<SafeCrackerGame> createState() => _SafeCrackerGameState();
}

class _SafeCrackerGameState extends State<SafeCrackerGame> {
  // Game Logic
  List<int> secretCode = [];
  List<int> currentGuess = [0, 1, 2, 3];
  int attemptsLeft = 10;
  List<Map<String, dynamic>> guessHistory = [];
  bool isGameActive = true;

  // --- TRANSLATIONS ---
  String getLabel(String key) {
    bool isKu = widget.language == 'ku';
    Map<String, String> labels = {
      'how_to_play': isKu ? 'چۆنیەتی یاریکردن' : 'HOW TO PLAY',
      'rule_1': isKu ? '١. کۆدی نهێنی ٤ ژمارەیی بدۆزەرەوە.' : '1. Guess the 4-digit secret code.',
      'rule_2': isKu ? '٢. ژمارەکان نابێت دووبارە بن.' : '2. Digits must be UNIQUE (no duplicates).',
      'bull_desc': isKu ? 'گا (Bull): ژمارەی ڕاست، شوێنی ڕاست.' : 'Bull: Correct digit, Correct place.',
      'cow_desc': isKu ? 'مانگا (Cow): ژمارەی ڕاست، شوێنی هەڵە.' : 'Cow: Correct digit, Wrong place.',
      'tip': isKu ? 'تێبینی: سەر یان خوارەوەی کارتەکان داگرە بۆ گۆڕینی ژمارە.' : 'Tip: Tap top/bottom of cards to change numbers.',
      'start_btn': isKu ? 'دەستپێکردن' : 'START HACKING',
      'attempts': isKu ? 'هەوڵەکان' : 'ATTEMPTS LEFT',
      'scan_btn': isKu ? 'پشکنینی کۆد' : 'SCAN CODE',
      'empty_log': isKu ? 'هیچ هەوڵێک نەدراوە...' : 'System Log Empty...',
      'error_unique': isKu ? 'ژمارەکان نابێت دووبارە بن!' : 'Digits must be unique!',
      'win_title': isKu ? 'کرایەوە' : 'UNLOCKED',
      'lose_title': isKu ? 'داخرا' : 'LOCKEDOUT',
      'secret_lbl': isKu ? 'کۆدی نهێنی' : 'SECRET CODE',
      'exit': isKu ? 'دەرچوون' : 'EXIT',
      'retry': isKu ? 'دیسان یاریکردن' : 'REBOOT SYSTEM',
    };
    return labels[key] ?? key;
  }

  @override
  void initState() {
    super.initState();
    _initGame();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  void _initGame() {
    setState(() {
      List<int> digits = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
      digits.shuffle();
      secretCode = digits.sublist(0, 4);
      
      currentGuess = [0, 1, 2, 3];
      attemptsLeft = 10;
      guessHistory = [];
      isGameActive = true;
    });
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E28),
        title: Text(getLabel('how_to_play'), style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(getLabel('rule_1'), style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 10),
              Text(getLabel('rule_2'), style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 15),
              Row(children: [
                const Icon(Icons.gps_fixed, color: Colors.pinkAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(getLabel('bull_desc'), style: const TextStyle(color: Colors.white70))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.gps_not_fixed, color: Colors.white70, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(getLabel('cow_desc'), style: const TextStyle(color: Colors.white70))),
              ]),
              const SizedBox(height: 20),
              Text(getLabel('tip'), style: const TextStyle(color: Colors.cyanAccent, fontStyle: FontStyle.italic, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: Text(getLabel('start_btn')),
          )
        ],
      ),
    );
  }

  // --- LOGIC ---

  void _changeDigit(int index, int direction) {
    if (!isGameActive) return;
    setState(() {
      int newVal = currentGuess[index] + direction;
      if (newVal > 9) newVal = 0;
      if (newVal < 0) newVal = 9;
      currentGuess[index] = newVal;
    });
  }

  void _submitGuess() {
    if (!isGameActive) return;

    if (currentGuess.toSet().length != 4) {
      _showMessage(getLabel('error_unique'));
      return;
    }

    setState(() {
      attemptsLeft--;

      int bulls = 0;
      int cows = 0;

      for (int i = 0; i < 4; i++) {
        if (currentGuess[i] == secretCode[i]) {
          bulls++;
        } else if (secretCode.contains(currentGuess[i])) {
          cows++;
        }
      }

      guessHistory.insert(0, {
        'guess': currentGuess.join(''),
        'bulls': bulls,
        'cows': cows,
      });

      if (bulls == 4) {
        _showEndDialog(true);
      } else if (attemptsLeft == 0) {
        _showEndDialog(false);
      }
    });
  }

  void _showEndDialog(bool won) {
    setState(() => isGameActive = false);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF050510),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: won ? Colors.cyanAccent : Colors.pinkAccent, width: 2)
        ),
        title: Icon(
          won ? Icons.lock_open : Icons.lock, 
          color: won ? Colors.cyanAccent : Colors.pinkAccent, 
          size: 60
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              won ? getLabel('win_title') : getLabel('lose_title'),
              style: TextStyle(
                fontFamily: 'Courier', 
                fontSize: 30, 
                fontWeight: FontWeight.bold,
                color: won ? Colors.cyanAccent : Colors.pinkAccent,
                letterSpacing: 2
              ),
            ),
            const SizedBox(height: 20),
            Text(getLabel('secret_lbl'), style: const TextStyle(color: Colors.grey, fontSize: 12)),
            Text(
              secretCode.join(''),
              style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold, letterSpacing: 5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(getLabel('exit'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _initGame();
            },
            style: ElevatedButton.styleFrom(backgroundColor: won ? Colors.cyan : Colors.pinkAccent),
            child: Text(getLabel('retry'), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.pinkAccent,
        duration: const Duration(seconds: 2),
      )
    );
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050510),
      appBar: AppBar(
        title: const Text("FLUX CRACKER", style: TextStyle(fontFamily: 'Courier', fontWeight: FontWeight.bold, letterSpacing: 2)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.cyanAccent),
          onPressed: () => Navigator.pop(context),
        ),
        foregroundColor: Colors.cyanAccent,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showInstructions,
          )
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. HUD
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(getLabel('attempts'), style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(
                    "$attemptsLeft", 
                    style: TextStyle(
                      color: attemptsLeft < 4 ? Colors.pinkAccent : Colors.white, 
                      fontSize: 24, 
                      fontWeight: FontWeight.bold
                    )
                  ),
                ],
              ),
            ),

            // 2. MAIN GAME AREA (Expanded)
            Expanded(
              flex: 3, // Give more space to the game area
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    
                    // DIGIT WHEELS (Cards)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (index) => _buildDigitCard(index)),
                    ),

                    const SizedBox(height: 30),

                    // SCAN BUTTON
                    GestureDetector(
                      onTap: _submitGuess,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 40),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF3a7bd5), Color(0xFF00d2ff)]),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(color: Colors.cyan.withOpacity(0.4), blurRadius: 20)],
                        ),
                        child: Center(
                          child: Text(
                            getLabel('scan_btn'), 
                            style: const TextStyle(
                              color: Colors.black, 
                              fontSize: 18, 
                              fontWeight: FontWeight.w900, 
                              letterSpacing: 1
                            )
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // 3. LOG HISTORY (Flexible Bottom)
            Flexible(
              flex: 2, // Takes less space than game area
              child: Container(
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white10),
                ),
                child: guessHistory.isEmpty 
                  ? Center(child: Text(getLabel('empty_log'), style: const TextStyle(color: Colors.white24)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(10),
                      itemCount: guessHistory.length,
                      itemBuilder: (context, index) {
                        final log = guessHistory[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(8),
                            border: Border(left: BorderSide(color: index == 0 ? Colors.cyanAccent : Colors.transparent, width: 4)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                log['guess'], 
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontFamily: 'Courier', fontWeight: FontWeight.bold, letterSpacing: 3)
                              ),
                              Row(
                                children: [
                                  _buildStatIcon(Icons.gps_fixed, "${log['bulls']}", Colors.pinkAccent), 
                                  const SizedBox(width: 15),
                                  _buildStatIcon(Icons.gps_not_fixed, "${log['cows']}", Colors.white70), 
                                ],
                              )
                            ],
                          ),
                        );
                      },
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDigitCard(int index) {
    bool isDuplicate = currentGuess.where((d) => d == currentGuess[index]).length > 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 5),
      width: 85, 
      height: 160, 
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDuplicate ? Colors.pinkAccent : Colors.white24,
          width: isDuplicate ? 2 : 1
        ),
        boxShadow: [
          if (isDuplicate) BoxShadow(color: Colors.pinkAccent.withOpacity(0.2), blurRadius: 15)
        ]
      ),
      child: Stack(
        children: [
          // Visuals
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween, 
            children: [
              // Top Arrow
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Icon(Icons.keyboard_arrow_up, color: Colors.white24, size: 30),
              ),
              
              // Number (Wrapped in FittedBox to prevent overflow)
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      "${currentGuess[index]}",
                      style: TextStyle(
                        fontSize: 60, 
                        fontWeight: FontWeight.bold, 
                        color: isDuplicate ? Colors.pinkAccent : Colors.white,
                        shadows: [if(!isDuplicate) const Shadow(color: Colors.cyanAccent, blurRadius: 20)]
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Arrow
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Icon(Icons.keyboard_arrow_down, color: Colors.white24, size: 30),
              ),
            ],
          ),

          // Click Zones
          Column(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent, 
                  onTap: () => _changeDigit(index, 1),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent, 
                  onTap: () => _changeDigit(index, -1),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStatIcon(IconData icon, String val, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 6),
        Text(val, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18)),
      ],
    );
  }
}