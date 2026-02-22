import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TriviaService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String myId = FirebaseAuth.instance.currentUser!.uid;

  // --- 1. START GAME (Clean Version) ---
  Future<void> startTrivia(String roomId, List<dynamic> members, int timeLimit) async {
    try {
      // Step A: Fetch Questions DIRECTLY from Firebase
      QuerySnapshot qSnap = await _db.collection('trivia_questions').get();
      
      List<Map<String, dynamic>> allQuestions = qSnap.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();

      // Safety Check: If no questions exist, we can't start the game.
      if (allQuestions.isEmpty) {
        throw Exception("❌ Error: No questions found in 'trivia_questions' collection in Firebase.");
      }

      // Step B: Shuffle and Pick 10
      allQuestions.shuffle();
      List<Map<String, dynamic>> selectedQuestions = allQuestions.take(10).toList();

      // Step C: Start Game
      await _db.collection('rooms').doc(roomId).update({
        'activeGame': 'Trivia',
        'gameState': 'playing',
        'gameData': {
          'stage': 0,
          'timeLimit': timeLimit,
          'questions': selectedQuestions,
          'alivePlayers': members,
          'answers': {},
          'startTime': FieldValue.serverTimestamp(),
          'winner': null,
          'processing': false,
        }
      });
    } catch (e) {
      print("Error starting trivia: $e");
      rethrow;
    }
  }

  // --- 2. SUBMIT ANSWER ---
  Future<void> submitAnswer(String roomId, int answerIndex) async {
    await _db.collection('rooms').doc(roomId).update({
      'gameData.answers.$myId': answerIndex
    });
  }

  // --- 3. EVALUATE STAGE ---
  Future<void> evaluateStage(String roomId, Map<String, dynamic> uiGameData) async {
    DocumentReference roomRef = _db.collection('rooms').doc(roomId);

    // Prevent double processing
    if (uiGameData['processing'] == true) return;
    await roomRef.update({'gameData.processing': true});

    try {
      DocumentSnapshot snap = await roomRef.get();
      if (!snap.exists) return;

      Map<String, dynamic> data = snap.data() as Map<String, dynamic>;
      Map<String, dynamic> gameData = data['gameData'];

      int stage = gameData['stage'];
      List questions = gameData['questions'];
      Map<String, dynamic> answers = gameData['answers'] ?? {};
      
      if (stage >= questions.length) return;
      
      int correctAnswer = questions[stage]['ans'];
      List<dynamic> alivePlayers = gameData['alivePlayers'] ?? [];
      List<String> nextAlive = [];

      // Check who answered correctly
      for (var p in alivePlayers) {
        String uid = p.toString();
        if (answers.containsKey(uid) && answers[uid] == correctAnswer) {
          nextAlive.add(uid);
        }
      }

      Map<String, dynamic> updates = {};

      // Logic: Game Over (No one left)
      if (nextAlive.isEmpty) {
        updates = {
          'gameState': 'finished',
          'gameData.winner': 'no_one', 
          'gameData.alivePlayers': [],
          'gameData.processing': false,
        };
      } 
      // Logic: Winner Found (Only 1 left, and we had more than 1 player initially)
      else if (nextAlive.length == 1 && alivePlayers.length > 1) {
        updates = {
          'gameState': 'finished',
          'gameData.winner': nextAlive.first,
          'gameData.alivePlayers': nextAlive,
          'gameData.processing': false,
        };
      } 
      // Logic: Continue to Next Round
      else {
        if (stage + 1 < questions.length) {
          updates = {
            'gameData.stage': stage + 1,
            'gameData.alivePlayers': nextAlive,
            'gameData.answers': {},
            'gameData.startTime': FieldValue.serverTimestamp(),
            'gameData.processing': false,
          };
        } else {
          // Logic: Game Over (Finished all 10 questions)
          updates = {
            'gameState': 'finished',
            'gameData.winner': nextAlive.first, // Winner is whoever survived till the end
            'gameData.alivePlayers': nextAlive,
            'gameData.processing': false,
          };
        }
      }

      await roomRef.update(updates);

    } catch (e) {
      print("Error in evaluateStage: $e");
      // Unlock processing if error occurs so we don't get stuck
      await roomRef.update({'gameData.processing': false});
    }
  }
}