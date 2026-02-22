import 'package:cloud_firestore/cloud_firestore.dart';

class MafiaService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 1. Start the Game & Assign Roles + Mafia Ranks
  Future<void> startMafiaGame(String roomId, List<dynamic> memberIds) async {
    DocumentSnapshot roomSnap = await _db.collection('rooms').doc(roomId).get();
    Map<String, dynamic> settings = roomSnap.get('mafiaSettings') ?? {};

    int mafiaCount = settings['mafiaCount'] ?? 1;
    bool hasDoctor = settings['hasDoctor'] ?? true;
    bool hasDetective = settings['hasDetective'] ?? true;

    int specialRolesCount = mafiaCount + (hasDoctor ? 1 : 0) + (hasDetective ? 1 : 0);
    if (memberIds.length < specialRolesCount + 1) {
      throw Exception("Need at least ${specialRolesCount + 1} players for these settings.");
    }

    List<String> playerIds = List<String>.from(memberIds);
    List<String> shuffled = List<String>.from(playerIds)..shuffle();
    
    Map<String, String> roles = {};
    Map<String, int> mafiaRanks = {}; // Track hierarchy: 1, 2, 3

    int index = 0;

    // --- Assign Mafia with Hierarchy ---
    for (int i = 0; i < mafiaCount; i++) {
      String uid = shuffled[index++];
      roles[uid] = "Mafia";
      mafiaRanks[uid] = i + 1; // 1 = Boss, 2 = Underboss, etc.
    }

    if (hasDoctor) roles[shuffled[index++]] = "Doctor";
    if (hasDetective) roles[shuffled[index++]] = "Detective";
    
    for (; index < shuffled.length; index++) {
      roles[shuffled[index]] = "Citizen";
    }

    await _db.collection('rooms').doc(roomId).update({
      'gameState': 'playing',
      'gameData': {
        'roles': roles,
        'mafiaRanks': mafiaRanks, // Save the ranks to the DB
        'phase': 'Night',
        'alivePlayers': playerIds,
        'actions': {}, 
        'mafiaKills': {}, // Each mafia member stores their own target choice
        'votes': {},   
        'lastEvent': "game_start_msg",
      }
    });
  }

  // 2. Switch Phase with Priority Logic
  Future<void> switchPhase(String roomId, String currentPhase) async {
    DocumentReference roomRef = _db.collection('rooms').doc(roomId);

    await _db.runTransaction((transaction) async {
      DocumentSnapshot snap = await transaction.get(roomRef);
      Map<String, dynamic> roomData = snap.data() as Map<String, dynamic>;
      Map<String, dynamic> gameData = Map<String, dynamic>.from(roomData['gameData']);
      List<String> alivePlayers = List<String>.from(gameData['alivePlayers']);
      Map<String, dynamic> roles = Map<String, dynamic>.from(gameData['roles']);
      Map<String, dynamic> mafiaRanks = Map<String, dynamic>.from(gameData['mafiaRanks'] ?? {});
      
      String nextPhase = (currentPhase == "Night") ? "Day" : "Night";
      String announcementKey = "";

      if (currentPhase == "Night") {
        // --- PRIORITY KILL LOGIC ---
        Map<String, dynamic> mafiaKills = Map<String, dynamic>.from(gameData['mafiaKills'] ?? {});
        String? finalKilledId;
        int highestPriorityFound = 999;

        // Loop through all kills submitted by Mafia members
        mafiaKills.forEach((voterId, targetId) {
          // Rule: Only consider the vote if the Mafia member is still alive
          if (alivePlayers.contains(voterId)) {
            int rank = mafiaRanks[voterId] ?? 999;
            // If this Mafia member has a better rank (1 is better than 2), their target is chosen
            if (rank < highestPriorityFound) {
              highestPriorityFound = rank;
              finalKilledId = targetId;
            }
          }
        });

        // Night Logic: Final Mafia Kill vs Doctor Save
        String? savedId = gameData['actions']?['save'];

        if (finalKilledId != null && finalKilledId != savedId) {
          alivePlayers.remove(finalKilledId);
          announcementKey = "citizen_died_msg"; 
        } else {
          announcementKey = "everyone_saved_msg";
        }
      } else {
        // Day Logic: Voting results (Majority wins)
        Map<String, dynamic> votes = Map<String, dynamic>.from(gameData['votes'] ?? {});
        if (votes.isNotEmpty) {
          Map<String, int> counts = {};
          for (var target in votes.values) counts[target] = (counts[target] ?? 0) + 1;

          int maxVotes = counts.values.reduce((a, b) => a > b ? a : b);
          List<String> winners = counts.entries.where((e) => e.value == maxVotes).map((e) => e.key).toList();

          if (winners.length > 1) {
            announcementKey = "tie_no_one_exiled"; 
          } else if (winners.first == "skip") {
            announcementKey = "no_one_voted_msg";
          } else {
            String votedOutId = winners.first;
            alivePlayers.remove(votedOutId);
            announcementKey = "player_exiled_msg";
          }
        } else {
          announcementKey = "no_one_voted_msg";
        }
      }

      // --- WIN CONDITION CHECK ---
      int mafiaCount = alivePlayers.where((id) => roles[id] == "Mafia").length;
      int citizenCount = alivePlayers.length - mafiaCount;

      String? winnerKey;
      if (mafiaCount == 0) winnerKey = "citizens_win";
      else if (mafiaCount >= citizenCount) winnerKey = "mafia_win";

      transaction.update(roomRef, {
        'gameData.phase': nextPhase,
        'gameData.alivePlayers': alivePlayers,
        'gameData.lastEvent': announcementKey,
        'gameData.votes': {},
        'gameData.actions': {},
        'gameData.mafiaKills': {}, // Reset Mafia kills every night
        if (winnerKey != null) 'gameState': 'finished',
        if (winnerKey != null) 'gameData.winner': winnerKey,
      });
    });
  }
}