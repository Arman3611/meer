import 'package:cloud_firestore/cloud_firestore.dart';

class SpyfallService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 1. Start a New Game / Start Next Round
  Future<void> startSpyfallGame(String roomId, List<dynamic> memberIds) async {
    if (memberIds.length < 3) throw Exception("Need at least 3 players.");

    QuerySnapshot locationSnap = await _db.collection('spyfall_locations').get();
    if (locationSnap.docs.isEmpty) throw Exception("No locations found!");

    var randomDoc = (locationSnap.docs..shuffle()).first;
    Map<String, dynamic> locData = randomDoc.data() as Map<String, dynamic>;
    
    List<String> players = List<String>.from(memberIds)..shuffle();
    String spyId = players.first;

    await _db.collection('rooms').doc(roomId).update({
      'gameState': 'playing', 
      'activeGame': 'Spyfall',
      'gameData': {
        'spyId': spyId,
        'location_en': locData['name_en'],
        'location_ku': locData['name_ku'],
        'members': memberIds,
        'votes': {}, // Reset votes for the new round
        'lastEvent': 'game_start_msg',
        'startTime': FieldValue.serverTimestamp(),
      }
    });
  }

  // 2. Resolve Round by Voting (Spy survives if they don't have the most votes)
  Future<void> endGameByVote(String roomId) async {
    DocumentReference roomRef = _db.collection('rooms').doc(roomId);

    await _db.runTransaction((transaction) async {
      DocumentSnapshot snap = await transaction.get(roomRef);
      Map<String, dynamic> roomData = snap.data() as Map<String, dynamic>;
      Map<String, dynamic> gameData = roomData['gameData'];
      Map<String, dynamic> votes = Map<String, dynamic>.from(gameData['votes'] ?? {});
      Map<String, dynamic> scores = Map<String, dynamic>.from(roomData['scores'] ?? {});
      
      String spyId = gameData['spyId'];

      // --- CALCULATE VOTE COUNTS ---
      Map<String, int> voteCounts = {};
      votes.forEach((voterId, targetId) {
        voteCounts[targetId] = (voteCounts[targetId] ?? 0) + 1;
      });

      int spyVotes = voteCounts[spyId] ?? 0;
      
      // Find the highest vote count received by anyone
      int maxVotesReceivedByAnyone = 0;
      if (voteCounts.isNotEmpty) {
        maxVotesReceivedByAnyone = voteCounts.values.reduce((a, b) => a > b ? a : b);
      }

      // --- NEW LOGIC: Spy loses if they have the MOST votes (even if tied for first)
      // Spy wins if someone else has more votes than them.
      bool spyCaught = (spyVotes == maxVotesReceivedByAnyone && spyVotes > 0);

      if (spyCaught) {
        // Citizens win: Everyone who voted correctly for the spy gets 1 point
        votes.forEach((voterId, targetId) {
          if (targetId == spyId) {
            scores[voterId] = (scores[voterId] ?? 0) + 1;
          }
        });
      } else {
        // Spy wins: They survived or someone else was voted more. Spy gets 3 points.
        scores[spyId] = (scores[spyId] ?? 0) + 3;
      }

      transaction.update(roomRef, {
        'gameState': 'finished',
        'gameData.winner': spyCaught ? 'citizens_win' : 'spy_win',
        'gameData.lastEvent': spyCaught ? 'spy_caught_msg' : 'spy_escaped_msg',
        'scores': scores, // Update leaderboard
      });
    });
  }

  // 3. Continuous Play: Next Round immediately
  Future<void> nextSpyfallRound(String roomId, List<dynamic> memberIds) async {
    await startSpyfallGame(roomId, memberIds);
  }

  // 4. Hard Reset: Called from RoomService (Wipes points and returns to lobby)
  Future<void> resetToLobby(String roomId) async {
    await _db.collection('rooms').doc(roomId).update({
      'gameState': 'lobby',
      'activeGame': null,
      'gameData': null,
      'scores': {}, // Reset points to 0 for everyone
    });
  }

  // Helper (Optional: can still be used for Agent UI reference if needed)
  Future<List<Map<String, dynamic>>> fetchAllBilingualLocations() async {
    QuerySnapshot snap = await _db.collection('spyfall_locations').get();
    return snap.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
  }
}