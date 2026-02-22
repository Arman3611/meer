import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/quoridor_service.dart';
import '../providers/language_provider.dart';

class QuoridorGamePage extends StatefulWidget {
  final String roomId;
  const QuoridorGamePage({super.key, required this.roomId});

  @override
  State<QuoridorGamePage> createState() => _QuoridorGamePageState();
}

class _QuoridorGamePageState extends State<QuoridorGamePage> with SingleTickerProviderStateMixin {
  final QuoridorService _service = QuoridorService();
  
  AnimationController? _pulseController;
  
  bool _isWallMode = false; 
  List<int>? _firstPoint; 

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this, 
      duration: const Duration(seconds: 1),
      lowerBound: 0.0,
      upperBound: 1.0,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String myId = FirebaseAuth.instance.currentUser!.uid;
    // ignore: unused_local_variable
    final lp = Provider.of<LanguageProvider>(context);

    // --- WOODEN THEME PALETTE ---
    final Color scaffoldBg = const Color(0xFF2D1B15); 
    final Color boardGrooveColor = const Color(0xFF4E342E); 
    final Color tileColor = const Color(0xFF1A120B); 
    final Color wallColor = const Color(0xFFDEB887); 

    return Scaffold(
      backgroundColor: scaffoldBg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("QUORIDOR", style: TextStyle(color: Color(0xFFDEB887), fontWeight: FontWeight.bold, letterSpacing: 3, fontFamily: 'Serif')),
        backgroundColor: Colors.black.withOpacity(0.3),
        flexibleSpace: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: Container(color: Colors.transparent))),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFFDEB887)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return Center(child: CircularProgressIndicator(color: wallColor));
          
          var data = snapshot.data!.data() as Map<String, dynamic>;
          if (data['winner'] != null) return _buildWinner(data['winner'], context);

          var gameData = data['gameData'];
          if (gameData == null || gameData['pawns'] == null) {
            return Center(child: CircularProgressIndicator(color: wallColor));
          }

          Map<String, dynamic> pawns = gameData['pawns'];
          List<dynamic> walls = gameData['walls'] ?? [];
          String turn = data['turn'];
          
          // --- SPECTATOR CHECK ---
          bool isSpectator = !pawns.containsKey(myId);
          bool isMyTurn = !isSpectator && turn == myId;
          int myWalls = isSpectator ? 0 : (pawns[myId]?['walls'] ?? 0);

          return Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.2,
                colors: [Color(0xFF3E2723), Color(0xFF1B0000)],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  
                  // --- HUD (Handles Spectator vs Player) ---
                  _buildWoodenHUD(isMyTurn, isSpectator, myWalls, wallColor),

                  // --- 3D WOODEN BOARD ---
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1.0,
                        child: Container(
                          margin: const EdgeInsets.all(16),
                          padding: const EdgeInsets.all(16), 
                          decoration: BoxDecoration(
                            color: const Color(0xFF3E2723), 
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.8), blurRadius: 20, offset: const Offset(0, 15)),
                              BoxShadow(color: Colors.white.withOpacity(0.05), blurRadius: 2, offset: const Offset(0, 1)), 
                            ],
                            border: Border.all(color: const Color(0xFF5D4037), width: 4), 
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: boardGrooveColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                double boardSize = constraints.maxWidth;
                                double cellSize = boardSize / 9;
                                
                                return Stack(
                                  children: [
                                    // 1. Grid Tiles
                                    ...List.generate(9, (r) => List.generate(9, (c) {
                                      return Positioned(
                                        top: r * cellSize, left: c * cellSize,
                                        width: cellSize, height: cellSize,
                                        child: GestureDetector(
                                          onTap: () {
                                            if (isMyTurn && !_isWallMode) _service.movePawn(widget.roomId, r, c);
                                          },
                                          child: Container(
                                            margin: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: tileColor,
                                              borderRadius: BorderRadius.circular(2),
                                              boxShadow: [
                                                 BoxShadow(color: Colors.white.withOpacity(0.1), offset: const Offset(-1, -1), blurRadius: 1),
                                                 BoxShadow(color: Colors.black.withOpacity(0.5), offset: const Offset(1, 1), blurRadius: 2)
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    })).expand((i) => i),

                                    // 2. Players (Dynamic Colors)
                                    for (var entry in pawns.entries) 
                                      _buildWoodenPawn(
                                        (entry.value['r'] as int), 
                                        (entry.value['c'] as int), 
                                        cellSize, 
                                        entry.key == myId, 
                                        _getPawnColor(entry.value['color'])
                                      ),

                                    // 3. Walls
                                    for (var w in walls)
                                      Positioned(
                                        top: (w['r'] * cellSize) + cellSize - 5,
                                        left: (w['c'] * cellSize) + cellSize - 5,
                                        child: Container(
                                          width: w['o'] == 0 ? (cellSize * 2) + 2 : 10,
                                          height: w['o'] == 1 ? (cellSize * 2) + 2 : 10,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(2),
                                            gradient: LinearGradient(
                                              colors: [wallColor, const Color(0xFFC19A6B), const Color(0xFF8D6E63)],
                                              begin: Alignment.topLeft, end: Alignment.bottomRight
                                            ),
                                            boxShadow: [
                                              BoxShadow(color: Colors.black.withOpacity(0.7), blurRadius: 4, offset: const Offset(2, 2)),
                                            ],
                                          ),
                                        ),
                                      ),

                                    // 4. Wall Placement Markers (Hidden if Spectator)
                                    if (isMyTurn && _isWallMode && !isSpectator)
                                      ...List.generate(8, (r) => List.generate(8, (c) {
                                        
                                        bool isStart = _firstPoint != null && _firstPoint![0] == r && _firstPoint![1] == c;
                                        bool isTargetRight = false;
                                        bool isTargetDown = false;

                                        if (_firstPoint != null) {
                                          if (r == _firstPoint![0] && c == _firstPoint![1] + 1) isTargetRight = true;
                                          if (c == _firstPoint![1] && r == _firstPoint![0] + 1) isTargetDown = true;
                                        }

                                        if (_firstPoint != null && !isStart && !isTargetRight && !isTargetDown) {
                                          return const SizedBox.shrink(); 
                                        }

                                        return Positioned(
                                          top: (r * cellSize) + cellSize - (cellSize / 2), 
                                          left: (c * cellSize) + cellSize - (cellSize / 2),
                                          width: cellSize, height: cellSize, 
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.translucent,
                                            onTap: () {
                                              if (_firstPoint == null) {
                                                setState(() => _firstPoint = [r, c]);
                                              } else {
                                                _handleSecondTap(r, c);
                                              }
                                            },
                                            child: Center(
                                              child: AnimatedContainer(
                                                duration: const Duration(milliseconds: 200),
                                                width: isStart || isTargetRight || isTargetDown ? 28 : 14, 
                                                height: isStart || isTargetRight || isTargetDown ? 28 : 14,
                                                decoration: BoxDecoration(
                                                  color: isStart ? Colors.white : (isTargetRight || isTargetDown ? wallColor : Colors.white.withOpacity(0.1)),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: isStart ? Colors.white : wallColor.withOpacity(0.8), width: 2),
                                                  boxShadow: (isTargetRight || isTargetDown) ? [BoxShadow(color: wallColor.withOpacity(0.5), blurRadius: 10)] : [],
                                                ),
                                                child: isTargetRight ? const Icon(Icons.arrow_forward, size: 16, color: Colors.black)
                                                  : isTargetDown ? const Icon(Icons.arrow_downward, size: 16, color: Colors.black)
                                                  : null,
                                              ),
                                            ),
                                          ),
                                        );
                                      })).expand((i) => i),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // --- CONTROLS (Hidden if Spectator) ---
                  if (!isSpectator)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3E2723),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20, offset: const Offset(0, -5))],
                        border: const Border(top: BorderSide(color: Color(0xFF5D4037), width: 2)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _woodenButton(
                            label: "MOVE PAWN",
                            icon: Icons.person_rounded,
                            isActive: !_isWallMode,
                            woodColor: const Color(0xFF8D6E63),
                            onTap: () => setState(() { _isWallMode = false; _firstPoint = null; }),
                          ),
                          _woodenButton(
                            label: _firstPoint == null ? "PLACE WALL" : "DIRECTION",
                            icon: Icons.view_week_rounded,
                            isActive: _isWallMode,
                            woodColor: wallColor,
                            onTap: () => setState(() { _isWallMode = true; _firstPoint = null; }),
                          ),
                        ],
                      ),
                    )
                  else
                    // Spectator Message
                    Container(
                      padding: const EdgeInsets.all(30),
                      child: const Text("You are spectating", style: TextStyle(color: Colors.white54)),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // --- HELPER: Map color string to Flutter Color ---
  Color _getPawnColor(String colorName) {
    switch (colorName) {
      case 'brown': return const Color(0xFF8D6E63);
      case 'red': return const Color(0xFFB71C1C);
      case 'blue': return Colors.blueAccent;
      case 'green': return Colors.greenAccent;
      case 'orange': return Colors.orangeAccent;
      case 'purple': return Colors.purpleAccent;
      default: return Colors.grey;
    }
  }

  // --- WIDGETS ---

  Widget _buildWoodenHUD(bool isMyTurn, bool isSpectator, int myWalls, Color wallColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Turn Badge
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: isMyTurn ? const Color(0xFF4E342E) : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isMyTurn ? const Color(0xFF8D6E63) : Colors.white24),
              boxShadow: isMyTurn ? [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 8)] : [],
            ),
            child: Row(
              children: [
                if (isMyTurn) 
                  const Padding(
                    padding: EdgeInsets.only(right: 8.0),
                    child: Icon(Icons.circle, size: 10, color: Colors.greenAccent),
                  ),
                Text(
                  isSpectator ? "SPECTATOR MODE" : (isMyTurn ? "YOUR TURN" : "WAITING..."),
                  style: TextStyle(color: isMyTurn ? const Color(0xFFFFCCBC) : Colors.white38, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                ),
              ],
            ),
          ),

          // Wall Counter (Only show if playing)
          if (!isSpectator)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF3E2723),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF5D4037)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), offset: const Offset(2, 2), blurRadius: 4)],
              ),
              child: Row(
                children: [
                  Container(width: 4, height: 16, color: wallColor, margin: const EdgeInsets.only(right: 4)),
                  Container(width: 4, height: 16, color: wallColor, margin: const EdgeInsets.only(right: 8)),
                  Text("x $myWalls", style: TextStyle(color: wallColor, fontWeight: FontWeight.w900, fontSize: 16)),
                ],
              ),
            )
        ],
      ),
    );
  }

  Widget _buildWoodenPawn(int r, int c, double cellSize, bool isMe, Color color) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 500),
      curve: Curves.fastLinearToSlowEaseIn,
      top: r * cellSize,
      left: c * cellSize,
      width: cellSize, height: cellSize,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 1. Selection Ring (Only for Me)
            if (isMe && _pulseController != null)
              AnimatedBuilder(
                animation: _pulseController!,
                builder: (context, child) => Container(
                  width: cellSize * 0.9 * (0.9 + (_pulseController!.value * 0.1)),
                  height: cellSize * 0.9 * (0.9 + (_pulseController!.value * 0.1)),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                  ),
                ),
              ),

            // 2. Drop Shadow
            Container(
              width: cellSize * 0.55,
              height: cellSize * 0.55,
              margin: const EdgeInsets.only(top: 6, left: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withOpacity(0.6),
                boxShadow: const [BoxShadow(color: Colors.black, blurRadius: 6)],
              ),
            ),

            // 3. Wood Pawn
            Container(
              width: cellSize * 0.60,
              height: cellSize * 0.60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.3, -0.4),
                  colors: [
                    color.withOpacity(0.9), // Highlight
                    color, // Base Wood
                    Color.lerp(color, Colors.black, 0.6)! // Shadow
                  ],
                  stops: const [0.1, 0.4, 1.0],
                ),
              ),
              child: isMe 
                ? Icon(Icons.star, color: Colors.white.withOpacity(0.8), size: 14) 
                : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _woodenButton({required String label, required IconData icon, required bool isActive, required Color woodColor, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: isActive ? 24 : 16, vertical: 14),
        decoration: BoxDecoration(
          color: isActive ? woodColor : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isActive ? Colors.transparent : Colors.white24, width: 2),
          gradient: isActive ? LinearGradient(colors: [woodColor, Color.lerp(woodColor, Colors.black, 0.3)!], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 8, offset: const Offset(2, 4))] : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isActive ? Colors.black87 : Colors.white54, size: 24),
            const SizedBox(width: 8),
            Text(
              label, 
              style: TextStyle(
                color: isActive ? Colors.black87 : Colors.white54, 
                fontWeight: FontWeight.bold, 
                letterSpacing: 1,
                fontSize: 12
              )
            ),
          ],
        ),
      ),
    );
  }

  void _handleSecondTap(int r, int c) {
    if (_firstPoint == null) return;
    int startR = _firstPoint![0];
    int startC = _firstPoint![1];

    if (r == startR && c == startC + 1) { 
      _service.placeWall(widget.roomId, startR, startC, 0); 
      setState(() { _isWallMode = false; _firstPoint = null; });
    } 
    else if (c == startC && r == startR + 1) {
      _service.placeWall(widget.roomId, startR, startC, 1); 
      setState(() { _isWallMode = false; _firstPoint = null; });
    }
    else {
      setState(() => _firstPoint = [r, c]); 
    }
  }

  Widget _buildWinner(String winnerId, BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events, color: Color(0xFFFFD700), size: 100),
          const SizedBox(height: 20),
          const Text("VICTORY!", style: TextStyle(color: Color(0xFFDEB887), fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 2)),
          const SizedBox(height: 30),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDEB887), foregroundColor: Colors.brown[900], padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15)),
            onPressed: () => Navigator.pop(context), 
            child: const Text("RETURN TO LOBBY", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1))
          )
        ],
      ),
    );
  }
}