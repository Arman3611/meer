import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SkyjoService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- 1. START GAME ---
  Future<void> startSkyjoGame(String roomId, List<dynamic> memberIds) async {
    List<Map<String, dynamic>> deck = _generateDeck();
    deck.shuffle();

    // Deal 12 cards (4 columns x 3 rows)
    Map<String, List<Map<String, dynamic>>> playerGrids = {};
    for (String uid in memberIds) {
      playerGrids[uid] = [];
      for (int i = 0; i < 12; i++) {
        var card = deck.removeLast();
        card['visible'] = false; 
        playerGrids[uid]!.add(card);
      }
    }

    // Flip top card for discard pile
    Map<String, dynamic> firstDiscard = deck.removeLast();
    firstDiscard['visible'] = true;

    await _firestore.collection('rooms').doc(roomId).update({
      'activeGame': 'Skyjo',
      'gameState': 'setup',
      'turn': memberIds[0],
      'deck': deck,
      'discardPile': [firstDiscard],
      'playerGrids': playerGrids,
      'scores': {for (var id in memberIds) id: 0},
      'winner': null,
      'playersReady': [], 
      'drawnCard': null, 
      'mustFlip': false, 
      'takenFromDiscard': false,
    });
  }

  // --- 2. SETUP PHASE ---
  Future<void> flipSetupCard(String roomId, int index) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot snap = await _firestore.collection('rooms').doc(roomId).get();
    var data = snap.data() as Map<String, dynamic>;

    Map<String, dynamic> grids = data['playerGrids'];
    List<dynamic> myGrid = List.from(grids[myId]);
    List<dynamic> readyList = List.from(data['playersReady'] ?? []);

    // 1. Check if specific card is already visible
    if (myGrid[index]['visible'] == true) return;

    // 2. Check if user has already flipped 2 cards. If so, BLOCK interaction.
    int currentVisibleCount = myGrid.where((c) => c['visible'] == true).length;
    if (currentVisibleCount >= 2) return; 
    
    // 3. Flip
    myGrid[index]['visible'] = true;
    grids[myId] = myGrid;

    // 4. Update Readiness
    int newVisibleCount = myGrid.where((c) => c['visible'] == true).length;
    if (newVisibleCount == 2 && !readyList.contains(myId)) {
      readyList.add(myId);
    }

    // 5. Start Game if all ready
    String gameState = data['gameState'];
    if (readyList.length == data['members'].length) {
      gameState = 'playing';
    }

    await _firestore.collection('rooms').doc(roomId).update({
      'playerGrids': grids,
      'playersReady': readyList,
      'gameState': gameState,
    });
  }

  // --- 3. DRAW ACTIONS (This fixes your error) ---
  Future<void> drawFromDeck(String roomId) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot snap = await _firestore.collection('rooms').doc(roomId).get();
    var data = snap.data() as Map<String, dynamic>;
    
    // Safety check: is it my turn?
    if (data['turn'] != myId) return;

    List<dynamic> deck = List.from(data['deck']);
    // If deck is empty, you would typically reshuffle discard, but simply returning for now
    if (deck.isEmpty) return; 

    Map<String, dynamic> card = deck.removeLast();
    card['visible'] = true;

    await _firestore.collection('rooms').doc(roomId).update({
      'deck': deck,
      'drawnCard': card, 
      'takenFromDiscard': false,
      'mustFlip': false,
    });
  }

  Future<void> takeFromDiscard(String roomId) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot snap = await _firestore.collection('rooms').doc(roomId).get();
    var data = snap.data() as Map<String, dynamic>;

    if (data['turn'] != myId) return;

    List<dynamic> discard = List.from(data['discardPile']);
    if (discard.isEmpty) return;
    
    Map<String, dynamic> card = discard.removeLast();

    await _firestore.collection('rooms').doc(roomId).update({
      'discardPile': discard,
      'drawnCard': card,
      'takenFromDiscard': true, 
      'mustFlip': false,
    });
  }

  // --- 4. PLAY TURN LOGIC ---

  // OPTION A: Swap held card with grid (OR Flip hidden card if mustFlip is true)
  Future<void> replaceCard(String roomId, int gridIndex) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot snap = await _firestore.collection('rooms').doc(roomId).get();
    var data = snap.data() as Map<String, dynamic>;

    // Handle "Must Flip" state (User discarded, now tapping grid to flip)
    if (data['mustFlip'] == true) {
      await _flipHiddenCard(roomId, gridIndex, data, myId);
      return;
    }

    Map<String, dynamic>? drawnCard = data['drawnCard'];
    if (drawnCard == null) return;

    Map<String, dynamic> grids = data['playerGrids'];
    List<dynamic> myGrid = List.from(grids[myId]);
    List<dynamic> discardPile = List.from(data['discardPile']);

    // Swap Logic
    Map<String, dynamic> oldCard = myGrid[gridIndex];
    oldCard['visible'] = true; 
    
    myGrid[gridIndex] = drawnCard; 
    discardPile.add(oldCard); 

    _checkColumnElimination(myGrid);
    grids[myId] = myGrid;
    
    await _passTurn(roomId, data, grids, discardPile);
  }

  // OPTION B: Discard the drawn card (Step 1)
  Future<void> discardDrawnCard(String roomId) async {
    DocumentSnapshot snap = await _firestore.collection('rooms').doc(roomId).get();
    var data = snap.data() as Map<String, dynamic>;

    if (data['takenFromDiscard'] == true) return; // Cannot discard if taken from discard!

    List<dynamic> discardPile = List.from(data['discardPile']);
    Map<String, dynamic>? drawnCard = data['drawnCard'];

    if (drawnCard == null) return;

    // Move to discard
    discardPile.add(drawnCard);

    // Update state: User must now flip a card
    await _firestore.collection('rooms').doc(roomId).update({
      'discardPile': discardPile,
      'drawnCard': null,
      'mustFlip': true, 
    });
  }

  // OPTION B: Flip a hidden card (Step 2 - Internal)
  Future<void> _flipHiddenCard(String roomId, int index, Map<String, dynamic> data, String myId) async {
    Map<String, dynamic> grids = data['playerGrids'];
    List<dynamic> myGrid = List.from(grids[myId]);
    List<dynamic> discardPile = List.from(data['discardPile']);

    // Can only flip hidden cards
    if (myGrid[index]['visible'] == true) return;

    myGrid[index]['visible'] = true;
    
    _checkColumnElimination(myGrid);
    grids[myId] = myGrid;

    await _passTurn(roomId, data, grids, discardPile);
  }

  // --- 5. LOGIC HELPERS ---

  void _checkColumnElimination(List<dynamic> grid) {
    for (int col = 0; col < 4; col++) {
      var c1 = grid[col];
      var c2 = grid[col + 4];
      var c3 = grid[col + 8];

      if (c1['visible'] && c2['visible'] && c3['visible'] && 
          c1['value'] != 'X' && 
          c1['value'] == c2['value'] && 
          c2['value'] == c3['value']) {
        
        // Clear column
        grid[col] = {'value': 'X', 'visible': true, 'color': 'grey'};
        grid[col + 4] = {'value': 'X', 'visible': true, 'color': 'grey'};
        grid[col + 8] = {'value': 'X', 'visible': true, 'color': 'grey'};
      }
    }
  }

  Future<void> _passTurn(String roomId, Map<String, dynamic> data, Map<String, dynamic> grids, List<dynamic> discard) async {
    List<dynamic> members = data['members'];
    String currentTurn = data['turn'];
    
    // Check if current player finished (all visible)
    bool roundOver = _checkIfRoundOver(grids);
    
    if (roundOver) {
      // Calculate Winner
      String? winnerId = _calculateWinner(grids, members);
      await _firestore.collection('rooms').doc(roomId).update({
        'playerGrids': grids,
        'discardPile': discard,
        'drawnCard': null,
        'mustFlip': false,
        'gameState': 'finished',
        'winner': winnerId,
      });
    } else {
      // Next Player
      int currentIndex = members.indexOf(currentTurn);
      int nextIndex = (currentIndex + 1) % members.length;
      
      await _firestore.collection('rooms').doc(roomId).update({
        'playerGrids': grids,
        'discardPile': discard,
        'drawnCard': null,
        'mustFlip': false,
        'takenFromDiscard': false,
        'turn': members[nextIndex],
      });
    }
  }

  bool _checkIfRoundOver(Map<String, dynamic> grids) {
    // If ANY player has all cards visible, round ends
    for (var grid in grids.values) {
      List<dynamic> cards = grid as List<dynamic>;
      bool allVisible = cards.every((c) => c['visible'] == true);
      if (allVisible) return true;
    }
    return false;
  }

  String _calculateWinner(Map<String, dynamic> grids, List<dynamic> members) {
    String winner = "";
    int lowestScore = 9999;

    grids.forEach((uid, gridList) {
      int score = 0;
      for (var card in gridList) {
        if (card['value'] != 'X') {
          score += (card['value'] as int); // Count both hidden and visible for final score
        }
      }
      if (score < lowestScore) {
        lowestScore = score;
        winner = uid;
      }
    });
    return winner;
  }

  List<Map<String, dynamic>> _generateDeck() {
    List<Map<String, dynamic>> deck = [];
    for(int i=0; i<5; i++) deck.add({'value': -2, 'color': 'blue'});
    for(int i=0; i<10; i++) deck.add({'value': -1, 'color': 'blue'});
    for(int i=0; i<15; i++) deck.add({'value': 0, 'color': 'cyan'});
    for(int v=1; v<=12; v++) {
      String color = (v <= 4) ? 'green' : (v <= 8) ? 'yellow' : 'red';
      for(int i=0; i<10; i++) deck.add({'value': v, 'color': color});
    }
    return deck;
  }
}