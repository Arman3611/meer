import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MathLabService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  // --- NEW: Sync Firestore data to Local RAM ---
  // Call this after login or when the Math Lab page opens
  static Future<void> syncGlobalToLocal() async {
    if (_uid == null) return;

    try {
      DocumentSnapshot snapshot = await _db.collection('math_leaderboard').doc(_uid).get();
      
      if (snapshot.exists) {
        final prefs = await SharedPreferences.getInstance();
        Map<String, dynamic> data = snapshot.data() as Map<String, dynamic>;
        Map<String, dynamic> scores = Map<String, dynamic>.from(data['scores'] ?? {});

        // Overwrite local memory with the account's actual records
        for (var entry in scores.entries) {
          await prefs.setInt('high_score_${entry.key}', entry.value as int);
        }
        print("Local RAM updated for user: $_uid");
      } else {
        // If no global data exists (new user), clear local data to start fresh
        await clearAllScores();
      }
    } catch (e) {
      print("Sync Error: $e");
    }
  }

  // 1. Save High Score (Local & Global)
  static Future<bool> saveHighScore(String gameKey, int score) async {
    final prefs = await SharedPreferences.getInstance();
    int currentLocalBest = prefs.getInt('high_score_$gameKey') ?? 0;

    if (score > currentLocalBest) {
      await prefs.setInt('high_score_$gameKey', score);

      if (_uid != null) {
        await _updateGlobalLeaderboard(gameKey, score);
      }
      return true;
    }
    return false;
  }

  // 2. Update Firestore
  static Future<void> _updateGlobalLeaderboard(String gameKey, int newScore) async {
    if (_uid == null) return;

    final user = FirebaseAuth.instance.currentUser;
    String? rawName = user?.displayName;
    String? emailName = user?.email != null ? user!.email!.split('@')[0] : null;
    String finalUsername = rawName ?? emailName ?? "Lab Member";

    DocumentReference userRef = _db.collection('math_leaderboard').doc(_uid);

    try {
      await _db.runTransaction((transaction) async {
        DocumentSnapshot snapshot = await transaction.get(userRef);

        if (!snapshot.exists) {
          transaction.set(userRef, {
            'username': finalUsername,
            'totalScore': newScore,
            'scores': {gameKey: newScore},
            'lastUpdated': FieldValue.serverTimestamp(),
          });
        } else {
          Map<String, dynamic> data = snapshot.data() as Map<String, dynamic>;
          Map<String, dynamic> allScores = Map<String, dynamic>.from(data['scores'] ?? {});

          allScores[gameKey] = newScore;
          
          int newTotalScore = 0;
          allScores.forEach((key, val) => newTotalScore += (val as int));

          transaction.update(userRef, {
            'username': finalUsername, 
            'totalScore': newTotalScore,
            'scores': allScores,
            'lastUpdated': FieldValue.serverTimestamp(),
          });
        }
      });
      print("Global record updated for: $finalUsername");
    } catch (e) {
      print("Firebase Save Error: $e");
    }
  }

  // 3. Get High Score (Local)
  static Future<int> getHighScore(String gameKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('high_score_$gameKey') ?? 0;
  }

  // 4. Clear all scores (Use this on Logout)
  static Future<void> clearAllScores() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    for (String key in keys) {
      if (key.startsWith('high_score_')) {
        await prefs.remove(key);
      }
    }
    print("Local scores cleared.");
  }
}