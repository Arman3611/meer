import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UnoService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- 1. START GAME ---
  Future<void> startUnoGame(String roomId, List<dynamic> memberIds) async {
    List<Map<String, dynamic>> deck = _generateDeck();
    deck.shuffle();

    // Deal 7 cards to each player
    Map<String, List<Map<String, dynamic>>> playerHands = {};
    for (String uid in memberIds) {
      playerHands[uid] = [];
      for (int i = 0; i < 7; i++) {
        if (deck.isNotEmpty) playerHands[uid]!.add(deck.removeLast());
      }
    }

    // Start Discard Pile (Ensure first card isn't Wild if possible)
    Map<String, dynamic> firstCard = deck.removeLast();
    while (firstCard['color'] == 'black' && deck.isNotEmpty) {
      deck.insert(0, firstCard);
      firstCard = deck.removeLast();
    }

    // Initialize Game State
    await _firestore.collection('rooms').doc(roomId).update({
      'activeGame': 'Uno',
      'gameState': 'playing',
      'turn': memberIds[0], // First player starts
      'direction': 1, // 1 = Clockwise
      'currentValue': firstCard['value'],
      'currentColor': firstCard['color'],
      'deck': deck,
      'discardPile': [firstCard],
      'playerHands': playerHands,
      'winner': null,
    });
  }

  // --- 2. PLAY CARD ---
  Future<void> playCard(String roomId, Map<String, dynamic> card, int cardIndex, String nextColor) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot roomSnap = await _firestore.collection('rooms').doc(roomId).get();
    var data = roomSnap.data() as Map<String, dynamic>;

    List<dynamic> members = data['members'];
    Map<String, dynamic> hands = data['playerHands'];
    List<dynamic> myHand = List.from(hands[myId]); // Create copy
    List<dynamic> discardPile = List.from(data['discardPile']);
    
    // Remove card from hand
    myHand.removeAt(cardIndex);
    hands[myId] = myHand;

    // Add to discard pile
    Map<String, dynamic> playedCard = Map.from(card);
    if (playedCard['color'] == 'black') {
      playedCard['color'] = nextColor; // Assign chosen color to Wild
    }
    discardPile.add(playedCard);

    // Check Win
    if (myHand.isEmpty) {
      await _firestore.collection('rooms').doc(roomId).update({
        'playerHands': hands,
        'discardPile': discardPile,
        'winner': myId,
        'gameState': 'finished'
      });
      return;
    }

    // Calculate Next Turn
    int currentIndex = members.indexOf(myId);
    int direction = data['direction'];
    int nextIndex = (currentIndex + direction) % members.length;
    if (nextIndex < 0) nextIndex += members.length;

    // Handle Action Cards
    String value = card['value'];
    if (value == 'skip') {
      nextIndex = (nextIndex + direction) % members.length;
    } else if (value == 'reverse') {
      direction *= -1;
      if (members.length == 2) { 
         nextIndex = currentIndex; // In 2-player, Reverse acts like Skip
      } else {
         nextIndex = (currentIndex + direction) % members.length;
      }
    } else if (value == 'draw2') {
      String victimId = members[nextIndex];
      List<dynamic> victimHand = List.from(hands[victimId]);
      _drawCards(victimHand, data['deck'], 2);
      hands[victimId] = victimHand;
      nextIndex = (nextIndex + direction) % members.length; // Skip victim
    } else if (value == 'wild_draw4') {
      String victimId = members[nextIndex];
      List<dynamic> victimHand = List.from(hands[victimId]);
      _drawCards(victimHand, data['deck'], 4);
      hands[victimId] = victimHand;
      nextIndex = (nextIndex + direction) % members.length; // Skip victim
    }
    
    if (nextIndex < 0) nextIndex += members.length;

    await _firestore.collection('rooms').doc(roomId).update({
      'playerHands': hands,
      'discardPile': discardPile,
      'deck': data['deck'],
      'currentColor': nextColor,
      'currentValue': value,
      'turn': members[nextIndex],
      'direction': direction,
    });
  }

  // --- 3. DRAW CARD ---
// --- 3. DRAW CARD (Updated Logic) ---
  Future<void> drawCard(String roomId) async {
    String myId = _auth.currentUser!.uid;
    DocumentSnapshot roomSnap = await _firestore.collection('rooms').doc(roomId).get();
    var data = roomSnap.data() as Map<String, dynamic>;
    
    List<dynamic> deck = List.from(data['deck']);
    List<dynamic> discardPile = List.from(data['discardPile']);
    Map<String, dynamic> hands = data['playerHands'];
    List<dynamic> myHand = List.from(hands[myId]);
    List<dynamic> members = data['members'];
    
    // --- 1. Reshuffle if deck is empty ---
    if (deck.isEmpty) {
      if (discardPile.length > 1) {
        // Keep top card, shuffle rest
        Map<String, dynamic> topCard = discardPile.removeLast();
        deck = List.from(discardPile)..shuffle();
        discardPile = [topCard];
      } else {
        return; // No cards left to draw
      }
    }

    // --- 2. Draw the card ---
    Map<String, dynamic> newCard = deck.removeLast();
    myHand.add(newCard);
    hands[myId] = myHand;

    // --- 3. Check if Playable ---
    String currentColor = data['currentColor'];
    String currentValue = data['currentValue'];
    
    bool isPlayable = (newCard['color'] == 'black') || // Wild
                      (newCard['color'] == currentColor) || // Same Color
                      (newCard['value'] == currentValue);   // Same Number

    // --- 4. Decide Turn ---
    String currentTurn = data['turn'];
    String nextTurn = currentTurn; // Default: Stay (allow player to play the card)

    if (!isPlayable) {
      // IF NOT PLAYABLE: Auto-pass turn
      int direction = data['direction'];
      int currentIndex = members.indexOf(myId);
      int nextIndex = (currentIndex + direction) % members.length;
      if (nextIndex < 0) nextIndex += members.length;
      nextTurn = members[nextIndex];
    }

    // Update Firestore
    await _firestore.collection('rooms').doc(roomId).update({
      'playerHands': hands,
      'deck': deck,
      'discardPile': discardPile, // In case we reshuffled
      'turn': nextTurn, 
    });
  }

  // --- HELPERS ---
  void _drawCards(List<dynamic> hand, List<dynamic> deck, int amount) {
    for (int i = 0; i < amount; i++) {
      if (deck.isNotEmpty) hand.add(deck.removeLast());
    }
  }

  List<Map<String, dynamic>> _generateDeck() {
    List<String> colors = ['red', 'blue', 'green', 'yellow'];
    List<Map<String, dynamic>> deck = [];

    for (var color in colors) {
      deck.add({'color': color, 'value': '0', 'type': 'number'});
      for (int i = 1; i <= 9; i++) {
        deck.add({'color': color, 'value': '$i', 'type': 'number'});
        deck.add({'color': color, 'value': '$i', 'type': 'number'});
      }
      for (var special in ['skip', 'reverse', 'draw2']) {
        deck.add({'color': color, 'value': special, 'type': 'action'});
        deck.add({'color': color, 'value': special, 'type': 'action'});
      }
    }
    for (int i = 0; i < 4; i++) {
      deck.add({'color': 'black', 'value': 'wild', 'type': 'wild'});
      deck.add({'color': 'black', 'value': 'wild_draw4', 'type': 'wild'});
    }
    return deck;
  }
}