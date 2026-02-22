import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/skyjo_service.dart';
import '../providers/language_provider.dart';

class SkyjoGamePage extends StatefulWidget {
  final String roomId;

  const SkyjoGamePage({super.key, required this.roomId});

  @override
  State<SkyjoGamePage> createState() => _SkyjoGamePageState();
}

class _SkyjoGamePageState extends State<SkyjoGamePage> with SingleTickerProviderStateMixin {
  final SkyjoService _service = SkyjoService();
  late AnimationController _hoverController;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String myId = FirebaseAuth.instance.currentUser!.uid;
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.4,
            colors: [Color(0xFF2C3E50), Color(0xFF000000)], 
            stops: [0.3, 1.0],
          ),
        ),
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.white));
              var data = snapshot.data!.data() as Map<String, dynamic>;

              if (data['winner'] != null) return _buildWinnerScreen(context, data['winner'], lp);

              String turn = data['turn'];
              String gameState = data['gameState'];
              bool isMyTurn = turn == myId;
              Map<String, dynamic>? drawnCard = data['drawnCard'];
              List<dynamic> myGrid = data['playerGrids'][myId] ?? [];
              
              // --- FIX: Safely handle empty Discard Pile ---
              List<dynamic> discardPile = data['discardPile'] ?? [];
              Map<String, dynamic>? topDiscard = discardPile.isNotEmpty ? discardPile.last : null;
              
              bool takenFromDiscard = data['takenFromDiscard'] == true;
              bool mustFlip = data['mustFlip'] == true;

              return Column(
                children: [
                  // --- 1. HEADER ---
                  _buildHeader(context, lp),

                  // --- 2. OPPONENTS ---
                  SizedBox(
                    height: 140, 
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: data['members'].length,
                      itemBuilder: (context, index) {
                        String uid = data['members'][index];
                        if (uid == myId) return const SizedBox.shrink();
                        return _buildOpponentCard(uid, data, turn == uid);
                      },
                    ),
                  ),

                  // --- 3. GAME TABLE ---
                  Expanded(
                    flex: 4,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (gameState == 'playing')
                          _buildGameTable(context, isMyTurn, drawnCard, topDiscard, takenFromDiscard, mustFlip, lp),
                        
                        if (gameState == 'setup')
                          Positioned(
                            top: 20,
                            child: _buildStatusPill(lp.translate('flip_two'), Colors.blueAccent),
                          ),
                      ],
                    ),
                  ),

                  // --- 4. PLAYER GRID ---
                  Expanded(
                    flex: 6,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                      child: _build3DPlayerGrid(context, myGrid, gameState, isMyTurn, drawnCard, takenFromDiscard, mustFlip),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // --- WIDGETS ---

  Widget _buildHeader(BuildContext context, LanguageProvider lp) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            lp.translate('skyjo').toUpperCase(),
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 3, shadows: [Shadow(color: Colors.black45, offset: Offset(2, 2), blurRadius: 4)]),
          ),
          GestureDetector(
            onTap: () => _confirmExit(context, lp),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.2), shape: BoxShape.circle, border: Border.all(color: Colors.redAccent.withOpacity(0.5), width: 2)),
              child: const Icon(Icons.power_settings_new_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmExit(BuildContext context, LanguageProvider lp) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C3E50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.white24)),
        title: Text(lp.translate('leave_game'), style: const TextStyle(color: Colors.white)),
        content: const Text("Are you sure you want to quit?", style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(lp.translate('cancel'), style: const TextStyle(color: Colors.white54))),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent), onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: Text(lp.translate('leave'), style: const TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  Widget _buildOpponentCard(String uid, Map<String, dynamic> data, bool isTurn) {
    List<dynamic> grid = data['playerGrids'][uid];
    int score = grid.where((c) => c['visible'] == true && c['value'] != 'X').fold(0, (sum, c) => sum + (c['value'] as int));

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snap) {
        String name = snap.data?['username'] ?? '...';
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 90, margin: const EdgeInsets.only(right: 12), padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: isTurn ? Colors.orange.withOpacity(0.2) : Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: isTurn ? Colors.orangeAccent : Colors.white10)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(name, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Expanded(child: FittedBox(fit: BoxFit.contain, child: SizedBox(width: 70, height: 80, child: _buildMiniGrid(grid)))),
              const SizedBox(height: 2),
              Text("$score pts", style: const TextStyle(color: Colors.white70, fontSize: 10)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniGrid(List<dynamic> grid) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.75),
      itemCount: 12,
      itemBuilder: (c, i) => Container(
        decoration: BoxDecoration(color: grid[i]['visible'] ? _getColor(grid[i]['color']) : Colors.white12, borderRadius: BorderRadius.circular(2), border: Border.all(color: Colors.white10, width: 0.5)),
        child: grid[i]['visible'] ? Center(child: Text("${grid[i]['value']}", style: const TextStyle(fontSize: 6, color: Colors.white, fontWeight: FontWeight.bold))) : null,
      ),
    );
  }
Widget _buildGameTable(BuildContext context, bool isMyTurn, Map<String, dynamic>? drawnCard, Map<String, dynamic>? topDiscard, bool takenFromDiscard, bool mustFlip, LanguageProvider lp) {
    // FIX: Wrapped in FittedBox to prevent overflow on small screens
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // --- DECK ---
              GestureDetector(
                onTap: (isMyTurn && drawnCard == null && !mustFlip) ? () => _service.drawFromDeck(widget.roomId) : null,
                child: _build3DCard(label: "DECK", isBack: true),
              ),
              const SizedBox(width: 40),
              
              // --- DISCARD PILE ---
              GestureDetector(
                onTap: () {
                  if (!isMyTurn || mustFlip) return; 

                  if (drawnCard == null) {
                    if (topDiscard != null) {
                      _service.takeFromDiscard(widget.roomId);
                    }
                  } else if (!takenFromDiscard) {
                    _service.discardDrawnCard(widget.roomId); 
                  }
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Show top card OR empty slot if null
                    topDiscard != null 
                      ? _build3DCard(card: topDiscard)
                      : Container(
                          width: 60, height: 90,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24, width: 1, style: BorderStyle.solid),
                          ),
                          child: const Center(child: Text("Empty", style: TextStyle(color: Colors.white30, fontSize: 10))),
                        ),

                    if (drawnCard != null && !takenFromDiscard && !mustFlip) 
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white30, width: 2)),
                          child: const Center(child: Icon(Icons.download_rounded, color: Colors.white, size: 32)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          
          // --- FLOATING CARD ---
          if (drawnCard != null) ...[
            const SizedBox(height: 20),
            AnimatedBuilder(
              animation: _hoverController,
              builder: (context, child) => Transform.translate(offset: Offset(0, -10 + (_hoverController.value * -5)), child: child),
              child: Column(
                children: [
                  _build3DCard(card: drawnCard, isHighlighted: true, scale: 1.1),
                  const SizedBox(height: 8),
                  _buildStatusPill(isMyTurn ? (takenFromDiscard ? "Must Swap" : "Swap or Discard") : "Opponent", isMyTurn ? Colors.orange : Colors.grey),
                ],
              ),
            )
          ],

          // --- MUST FLIP INDICATOR ---
          if (mustFlip && isMyTurn) ...[
            const SizedBox(height: 20),
            _buildStatusPill("Flip a Hidden Card!", Colors.redAccent),
          ]
        ],
      ),
    );
  }

  Widget _build3DPlayerGrid(BuildContext context, List<dynamic> myGrid, String gameState, bool isMyTurn, Map<String, dynamic>? drawnCard, bool takenFromDiscard, bool mustFlip) {
    return Transform(
      transform: Matrix4.identity()..setEntry(3, 2, 0.0015)..rotateX(0.1),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 350, height: 400,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.75),
            itemCount: 12,
            itemBuilder: (context, index) {
              var card = myGrid[index];
              bool visible = card['visible'] == true;
              
              // --- INTERACTION LOGIC ---
              bool canInteract = false;
              if (gameState == 'setup') canInteract = !visible; 
              else if (isMyTurn) {
                if (drawnCard != null) canInteract = true; 
                if (mustFlip) canInteract = !visible; 
              }

              return GestureDetector(
                onTap: canInteract ? () {
                  if (gameState == 'setup') {
                    _service.flipSetupCard(widget.roomId, index);
                  } else {
                    _service.replaceCard(widget.roomId, index);
                  }
                } : null,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (child, animation) {
                    final rotate = Tween(begin: pi, end: 0.0).animate(animation);
                    return AnimatedBuilder(
                      animation: rotate,
                      builder: (c, w) => Transform(transform: Matrix4.rotationY((ValueKey(visible) != child.key) ? min(rotate.value, pi/2) : rotate.value), alignment: Alignment.center, child: child),
                      child: child
                    );
                  },
                  child: visible
                      ? _build3DCard(key: ValueKey(true), card: card)
                      : (canInteract 
                          ? _buildTargetSlot(key: const ValueKey(false)) 
                          : _build3DCard(key: const ValueKey(false), isBack: true)),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _build3DCard({Key? key, Map<String, dynamic>? card, bool isBack = false, String? label, double scale = 1.0, bool isHighlighted = false}) {
    Color color = isBack ? const Color(0xFF34495E) : _getColor(card!['color']);
    String text = isBack ? (label ?? "SKYJO") : "${card!['value']}";
    if (!isBack && card!['value'] == 'X') return SizedBox(key: key, width: 60 * scale, height: 90 * scale); 

    return Container(
      key: key, width: 60 * scale, height: 90 * scale,
      child: Stack(
        children: [
          Positioned(top: 4, left: 0, right: 0, bottom: 0, child: Container(decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(8)))),
          Positioned(top: 0, left: 0, right: 0, bottom: 4, child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8), border: Border.all(color: isHighlighted ? Colors.white : Colors.white30, width: isHighlighted ? 2 : 1), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withOpacity(0.9), color]), boxShadow: isHighlighted ? [BoxShadow(color: Colors.white.withOpacity(0.5), blurRadius: 10)] : []), child: Center(child: isBack ? Icon(Icons.grid_view_rounded, color: Colors.white12, size: 24 * scale) : Text(text, style: TextStyle(fontSize: 28 * scale, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(color: Colors.black26, offset: Offset(1, 1))]))))),
          Positioned(top: 0, left: 0, child: Container(width: 30 * scale, height: 30 * scale, decoration: BoxDecoration(borderRadius: const BorderRadius.only(topLeft: Radius.circular(8)), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white.withOpacity(0.4), Colors.transparent])))),
        ],
      ),
    );
  }

  Widget _buildTargetSlot({Key? key}) {
    return Container(key: key, margin: const EdgeInsets.only(bottom: 4), decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.yellowAccent, width: 2)), child: const Center(child: Icon(Icons.swap_vert, color: Colors.yellowAccent)));
  }

  Widget _buildStatusPill(String text, Color color) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: color)), child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)));
  }

  Color _getColor(String colorName) {
    if (colorName == 'blue') return const Color(0xFF2980B9);
    if (colorName == 'cyan') return const Color(0xFF1ABC9C);
    if (colorName == 'green') return const Color(0xFF27AE60);
    if (colorName == 'yellow') return const Color(0xFFF39C12);
    if (colorName == 'red') return const Color(0xFFC0392B);
    return Colors.grey;
  }

  Widget _buildWinnerScreen(BuildContext context, String winnerId, LanguageProvider lp) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events, size: 80, color: Colors.amber),
          FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance.collection('users').doc(winnerId).get(),
            builder: (context, snap) => Text("${snap.data?['username'] ?? 'Unknown'} Wins!", style: const TextStyle(color: Colors.white, fontSize: 24)),
          ),
          const SizedBox(height: 40),
          ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text("Back"))
        ],
      ),
    );
  }
}