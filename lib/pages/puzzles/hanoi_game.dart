import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/language_provider.dart';

class HanoiGame extends StatefulWidget {
  final String language;
  const HanoiGame({super.key, required this.language});

  @override
  State<HanoiGame> createState() => _HanoiGameState();
}

class _HanoiGameState extends State<HanoiGame> {
  // Game Configuration
  int numDisks = 3;
  int moves = 0;
  int minMoves = 7;
  
  // The 3 Rods: Each holds a list of integers (disk sizes)
  List<List<int>> rods = [[], [], []];
  bool isGameActive = true;

  @override
  void initState() {
    super.initState();
    _initGame(3);
    
    // --- NEW: SHOW INSTRUCTIONS ON START ---
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  void _initGame(int disks) {
    setState(() {
      numDisks = disks;
      minMoves = (1 << disks) - 1; // 2^n - 1
      moves = 0;
      isGameActive = true;
      
      rods = [[], [], []];
      for (int i = numDisks; i >= 1; i--) {
        rods[0].add(i);
      }
    });
  }

  // --- NEW: INSTRUCTIONS DIALOG ---
  void _showInstructions() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: Colors.amber),
            const SizedBox(width: 10),
            Text(lp.translate('how_to_play'), style: const TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRuleItem(Icons.flag, lp.translate('hanoi_obj'), Colors.greenAccent),
            const SizedBox(height: 15),
            _buildRuleItem(Icons.looks_one, lp.translate('hanoi_rule_1'), Colors.white70),
            const SizedBox(height: 10),
            _buildRuleItem(Icons.block, lp.translate('hanoi_rule_2'), Colors.redAccent),
            const SizedBox(height: 20),
            Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMiniDisk(3, Colors.orange),
                    const Icon(Icons.arrow_forward, color: Colors.white54, size: 16),
                    Column(
                      children: [
                         // Visual example of small on big (Good)
                        _buildMiniDisk(1, Colors.cyan),
                        _buildMiniDisk(3, Colors.orange),
                      ],
                    ),
                    const SizedBox(width: 20),
                    const Icon(Icons.check, color: Colors.green),
                  ],
                ),
              ),
            )
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber, 
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
            ),
            child: Text(lp.translate('start_btn')),
          )
        ],
      ),
    );
  }

  Widget _buildRuleItem(IconData icon, String text, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4))),
      ],
    );
  }

  Widget _buildMiniDisk(int width, Color color) {
    return Container(
      width: width * 10.0,
      height: 6,
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
    );
  }

  // --- LOGIC ---

  bool _canMove(int diskSize, int targetRodIndex) {
    if (!isGameActive) return false;
    List<int> targetStack = rods[targetRodIndex];
    if (targetStack.isEmpty) return true;
    return diskSize < targetStack.last;
  }

  void _moveDisk(int diskSize, int targetRodIndex) {
    int sourceRodIndex = -1;
    for (int i = 0; i < 3; i++) {
      if (rods[i].isNotEmpty && rods[i].last == diskSize) {
        sourceRodIndex = i;
        break;
      }
    }

    if (sourceRodIndex == -1 || sourceRodIndex == targetRodIndex) return;

    setState(() {
      rods[sourceRodIndex].removeLast();
      rods[targetRodIndex].add(diskSize);
      moves++;
      _checkWin();
    });
  }

  void _checkWin() {
   if (rods[2].length == numDisks) {
     setState(() {
       isGameActive = false;
     });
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
        title: const Icon(Icons.emoji_events, color: Colors.amber, size: 60),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              lp.translate('winner'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.greenAccent),
            ),
            const SizedBox(height: 10),
            Text(
              "${lp.translate('solved_msg')} $moves ${lp.translate('moves_suffix')}",
              style: const TextStyle(color: Colors.white70),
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
              _initGame(numDisks);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
            child: Text(lp.translate('play_again')),
          ),
        ],
      ),
    );
  }

  // --- UI HELPERS ---

  Color _getDiskColor(int size) {
    const colors = [
      Color(0xFF00E5FF), // Cyan
      Color(0xFF76FF03), // Lime
      Color(0xFFFFEA00), // Yellow
      Color(0xFFFF3D00), // Orange
      Color(0xFFD500F9), // Purple
      Color(0xFF2979FF), // Blue
    ];
    return colors[(size - 1) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(lp.translate('hanoi_title')),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 22),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        // --- NEW: HELP BUTTON ---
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
              // 1. HUD / STATS
              _buildHUD(lp),

              // 2. DIFFICULTY SELECTOR
              _buildDifficultySelector(lp),

              const Spacer(),

              // 3. GAME STAGE (The Rods)
              _buildGameStage(lp),

              const Spacer(),

              // 4. RESET BUTTON
              Padding(
                padding: const EdgeInsets.only(bottom: 30),
                child: ElevatedButton.icon(
                  onPressed: () => _initGame(numDisks),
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
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            const Icon(Icons.open_with, color: Colors.amber),
            const SizedBox(width: 8),
            Text(
              "$moves",
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(width: 5),
            Text(lp.translate('moves_label'), style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
          ]),
          Row(children: [
            const Icon(Icons.flag, color: Colors.greenAccent),
            const SizedBox(width: 8),
            Text(
              "$minMoves",
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(width: 5),
            Text(lp.translate('goal_label'), style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
          ]),
        ],
      ),
    );
  }

  Widget _buildDifficultySelector(LanguageProvider lp) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [3, 4, 5].map((d) {
        bool isActive = numDisks == d;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: GestureDetector(
            onTap: () => _initGame(d),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: isActive ? Colors.amber : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isActive ? Colors.amber : Colors.grey),
              ),
              child: Text(
                "$d ${lp.translate('disks_label')}",
                style: TextStyle(
                  color: isActive ? Colors.black : Colors.grey,
                  fontWeight: FontWeight.bold
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGameStage(LanguageProvider lp) {
    return Container(
      height: 330,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F2027), Color(0xFF2C5364)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border.all(color: const Color(0xFF2C3E50), width: 4),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildRod(0),
                _buildRod(1),
                _buildRod(2),
              ],
            ),
          ),
          Container(
            height: 15,
            decoration: BoxDecoration(
              color: const Color(0xFF455A64),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildLabel(lp.translate('rod_start')),
              _buildLabel(lp.translate('rod_aux')),
              _buildLabel(lp.translate('rod_end')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return SizedBox(
      width: 90,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white.withOpacity(0.5), 
          fontWeight: FontWeight.bold, 
          fontSize: 14,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildRod(int rodIndex) {
    List<int> currentStack = rods[rodIndex];

    return DragTarget<int>(
      onWillAccept: (data) {
        if (data == null) return false;
        return _canMove(data, rodIndex);
      },
      onAccept: (diskSize) {
        _moveDisk(diskSize, rodIndex);
      },
      builder: (context, candidateData, rejectedData) {
        Color rodColor = Colors.white12;
        if (candidateData.isNotEmpty) {
          bool isValid = _canMove(candidateData.first!, rodIndex);
          rodColor = isValid ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2);
        }

        return Container(
          width: 90, 
          decoration: BoxDecoration(
            color: rodColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: 6,
                height: 220,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: currentStack.reversed.map((size) {
                  bool isTopDisk = (size == currentStack.last);
                  return Draggable<int>(
                    data: size,
                    maxSimultaneousDrags: (isTopDisk && isGameActive) ? 1 : 0, 
                    feedback: Material(
                      color: Colors.transparent,
                      child: _buildDisk(size, isDragging: true),
                    ),
                    childWhenDragging: Opacity(
                      opacity: 0.3, 
                      child: _buildDisk(size)
                    ),
                    child: _buildDisk(size),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDisk(int size, {bool isDragging = false}) {
    double width = 30.0 + (size * 14.0); 
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      height: 28,
      width: width,
      decoration: BoxDecoration(
        color: _getDiskColor(size),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black26, width: 1),
        boxShadow: isDragging 
          ? [const BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 5))]
          : [const BoxShadow(color: Colors.black26, blurRadius: 2, offset: Offset(0, 1))],
      ),
    );
  }
}