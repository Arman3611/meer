import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/uno_service.dart';
import '../providers/language_provider.dart';

class UnoGamePage extends StatelessWidget {
  final String roomId;
  final UnoService _unoService = UnoService();

  UnoGamePage({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    final String myId = FirebaseAuth.instance.currentUser!.uid;
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('rooms').doc(roomId).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.white));
              var data = snapshot.data!.data() as Map<String, dynamic>;

              if (data['winner'] != null) return _buildWinnerScreen(context, data['winner'], lp);

              String turn = data['turn'];
              String currentColor = data['currentColor'];
              String currentValue = data['currentValue'];
              List<dynamic> myHand = data['playerHands'][myId] ?? [];
              List<dynamic> discardPile = data['discardPile'];
              Map<String, dynamic> topCard = discardPile.last;
              bool isMyTurn = turn == myId;

              return Column(
                children: [
                      // --- 1. HEADER ---
                  _buildHeader(context, lp),
                  
                  const SizedBox(height: 10),
                  
                  // --- 2. OPPONENTS LIST (FIXED HEIGHT) ---
                  // Increased height from 110 to 125 to prevent overflow error
                  SizedBox(
                    height: 140, 
                    child: _buildOpponentList(data['members'], data['playerHands'], turn, myId),
                  ),

                  const Spacer(),


                  // --- 3. CENTER TABLE ---
                  _buildGameTable(context, isMyTurn, topCard, lp, currentColor),

                  const Spacer(),

                  // --- 4. TURN INDICATOR ---
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: isMyTurn ? 1.0 : 0.0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Colors.green, Colors.teal]),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(color: Colors.green.withOpacity(0.5), blurRadius: 15, spreadRadius: 2)
                        ],
                      ),
                      child: Text(
                        lp.translate('your_turn'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 16),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 20),

                  // --- 5. MY HAND (REALISTIC FAN) ---
                  _buildRealisticHand(context, myHand, isMyTurn, currentColor, currentValue, lp),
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
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white70),
            onPressed: () => Navigator.pop(context),
          ),
          Text(
            lp.translate('uno').toUpperCase(),
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 3),
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white70),
            onPressed: () {}, 
          ),
        ],
      ),
    );
  }

  Widget _buildOpponentList(List<dynamic> members, Map<String, dynamic> hands, String turn, String myId) {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: members.length,
      itemBuilder: (context, index) {
        String memberId = members[index];
        if (memberId == myId) return const SizedBox.shrink();
        int cardCount = (hands[memberId] as List).length;
        bool isTurn = turn == memberId;

        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance.collection('users').doc(memberId).get(),
          builder: (context, userSnap) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.only(right: 15),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                color: isTurn ? Colors.white.withOpacity(0.15) : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: isTurn ? Border.all(color: Colors.orangeAccent, width: 2) : Border.all(color: Colors.white10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white12,
                        child: const Icon(Icons.person, color: Colors.white, size: 28),
                      ),
                      if (isTurn)
                        Positioned(
                          right: 0, bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                            child: const Icon(Icons.bolt, size: 10, color: Colors.white),
                          ),
                        )
                    ],
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 80),
                    child: Text(
                      userSnap.data?['username'] ?? '...',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: const Color.fromARGB(66, 255, 255, 255), borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.style, size: 10, color: Colors.white70),
                        const SizedBox(width: 4),
                        Text("$cardCount", style: const TextStyle(color: Colors.white70, fontSize: 10)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- THE NEW REALISTIC HAND (Using Stack & Transform) ---
  Widget _buildRealisticHand(BuildContext context, List<dynamic> myHand, bool isMyTurn, String activeColor, String activeValue, LanguageProvider lp) {
    if (myHand.isEmpty) return const SizedBox(height: 220);

    return Container(
      height: 220,
      alignment: Alignment.bottomCenter,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        physics: const BouncingScrollPhysics(),
        child: Container(
          height: 220,
          padding: const EdgeInsets.symmetric(horizontal: 50),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(myHand.length, (index) {
              Map<String, dynamic> card = myHand[index] as Map<String, dynamic>;
              bool playable = isMyTurn && _isPlayable(card, activeColor, activeValue);
              
              // Math for the Fan Arc
              double totalCards = myHand.length.toDouble();
              double centerIndex = (totalCards - 1) / 2;
              double distFromCenter = index - centerIndex;
              double rotationAngle = distFromCenter * 0.05; // Gentle curve
              double yOffset = distFromCenter.abs() * 2; // Slight dip at edges

              return GestureDetector(
                onTap: playable ? () => _handleCardPlay(context, card, index, lp) : null,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001) // 3D Perspective
                    ..translate(0.0, playable ? -40.0 : yOffset) // Pop up if playable
                    ..rotateZ(rotationAngle),
                  child: Align(
                    widthFactor: 0.6, // Overlap factor (0.6 = 40% overlap)
                    child: Opacity(
                      opacity: (isMyTurn && !playable) ? 0.5 : 1.0,
                      child: _buildUnoCard(card, scale: 1.1),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildGameTable(BuildContext context, bool isMyTurn, Map<String, dynamic> topCard, LanguageProvider lp, String currentColor) {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Draw Pile
          GestureDetector(
            onTap: isMyTurn ? () => _unoService.drawCard(roomId) : null,
            child: Container(
              width: 100, height: 150,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1c1c1c), Color(0xFF383838)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12, width: 1),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 15, offset: Offset(0, 10))],
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.orangeAccent, width: 3),
                    shape: BoxShape.circle,
                  ),
                  child: const Text("UNO", style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.w900, fontSize: 14)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 40),
          
          // Discard Pile with Neon Glow
          Container(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: _getFlutterColor(currentColor).withOpacity(0.8),
                  blurRadius: 40,
                  spreadRadius: 2,
                )
              ],
            ),
            child: Transform.rotate(
              angle: -0.05,
              child: _buildUnoCard(topCard, scale: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnoCard(Map<String, dynamic> cardData, {double scale = 1.0}) {
    String colorName = cardData['color'];
    String value = cardData['value'];
    Color color = _getFlutterColor(colorName);
    
    String displayValue = value;
    IconData? centerIcon;
    if (value == 'skip') centerIcon = Icons.block;
    else if (value == 'reverse') centerIcon = Icons.cached;
    else if (value == 'draw2') displayValue = "+2";
    else if (value == 'wild') centerIcon = Icons.all_inclusive;
    else if (value == 'wild_draw4') displayValue = "+4";

    return Container(
      width: 90 * scale,
      height: 140 * scale,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(4, 4))],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withOpacity(0.8), color, const Color.fromARGB(255, 129, 129, 129).withOpacity(0.2)],
        ),
      ),
      child: Stack(
        children: [
          // Center Oval
          Center(
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 80 * scale, height: 50 * scale,
                decoration: BoxDecoration(
                  color: const Color.fromARGB(255, 255, 255, 255).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
            ),
          ),
          // Icon/Text
          Center(
            child: centerIcon != null 
              ? Icon(centerIcon, size: 50 * scale, color: Colors.white, shadows: const [Shadow(color: Colors.black38, blurRadius: 5, offset: Offset(2,2))])
              : Text(
                  displayValue, 
                  style: TextStyle(fontSize: 48 * scale, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(color: Colors.black38, blurRadius: 5, offset: Offset(2,2))])
                ),
          ),
          // Corners
         // --- Top Left Corner ---
Positioned(
  top: 5, 
  left: 8, 
  child: Container(
    width: 28 * scale, // Fixed width for perfect circle shape
    height: 28 * scale,
    alignment: Alignment.center,
    decoration: BoxDecoration(
       color: const Color.fromARGB(255, 255, 255, 255).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(50),
    ),
    child: Text(
      _getCornerText(value), 
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14 * scale, // Slightly smaller to fit in circle
        fontWeight: FontWeight.bold, 
        color: Colors.white
      )
    ),
  ),
),

// --- Bottom Right Corner (Rotated) ---
Positioned(
  bottom: 5, 
  right: 8, 
  child: Transform.rotate(
    angle: pi, 
    child: Container(
      width: 28 * scale,
      height: 28 * scale,
      alignment: Alignment.center,
      decoration: BoxDecoration(
           color: const Color.fromARGB(255, 255, 255, 255).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        _getCornerText(value), 
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14 * scale, 
          fontWeight: FontWeight.bold, 
          color: Colors.white
        )
      ),
    ),
  ),
),
        ],
      ),
    );
  }

  // --- LOGIC ---

  bool _isPlayable(Map<String, dynamic> card, String activeColor, String activeValue) {
    if (card['color'] == 'black') return true;
    if (card['color'] == activeColor) return true;
    if (card['value'] == activeValue) return true;
    return false;
  }

  void _handleCardPlay(BuildContext context, Map<String, dynamic> card, int index, LanguageProvider lp) {
    if (card['color'] == 'black') {
      _showColorPicker(context, (color) => _unoService.playCard(roomId, card, index, color), lp);
    } else {
      _unoService.playCard(roomId, card, index, card['color']);
    }
  }

  void _showColorPicker(BuildContext context, Function(String) onSelect, LanguageProvider lp) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C3E50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(lp.translate('pick_color'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['red', 'blue', 'green', 'yellow'].map((c) => GestureDetector(
            onTap: () { Navigator.pop(context); onSelect(c); },
            child: Container(
              width: 50, height: 50,
              decoration: BoxDecoration(color: _getFlutterColor(c), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            ),
          )).toList(),
        ),
      ),
    );
  }

  String _getCornerText(String val) {
    if (val == 'wild') return 'W';
    if (val == 'wild_draw4') return '+4';
    if (val == 'draw2') return '+2';
    if (val == 'skip') return '⊘';
    if (val == 'reverse') return '⇄';
    return val;
  }

  Color _getFlutterColor(String name) {
    switch (name) {
      case 'red': return const Color(0xFFFF5555);
      case 'blue': return const Color(0xFF5555FF);
      case 'green': return const Color(0xFF55AA55);
      case 'yellow': return const Color(0xFFFFAA00);
      case 'black': return const Color(0xFF2D2D2D);
      default: return Colors.grey;
    }
  }

  Widget _buildWinnerScreen(BuildContext context, String winnerId, LanguageProvider lp) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events_rounded, size: 100, color: Colors.amber),
          const SizedBox(height: 20),
          FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance.collection('users').doc(winnerId).get(),
            builder: (context, snap) => Text("${snap.data?['username'] ?? 'Unknown'} ${lp.translate('winner')}", style: const TextStyle(color: Colors.white, fontSize: 32)),
          ),
          const SizedBox(height: 40),
          ElevatedButton(onPressed: () => Navigator.pop(context), child: Text(lp.translate('back_to_lobby'))),
        ],
      ),
    );
  }
}