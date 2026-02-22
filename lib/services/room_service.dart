import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RoomService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String myId = FirebaseAuth.instance.currentUser!.uid;

  // --- ROOM MANAGEMENT ---

  Future<void> createRoom(String roomName) async {
    await _db.collection('rooms').add({
      'roomName': roomName,
      'createdBy': myId,
      'members': [myId],
      'createdAt': FieldValue.serverTimestamp(),
      'activeGame': null,
      'gameState': 'lobby',
    });
  }

  Future<void> leaveRoom(String roomId) async {
    await _db.collection('rooms').doc(roomId).update({
      'members': FieldValue.arrayRemove([myId])
    });
  }

  Future<void> kickMember(String roomId, String memberId) async {
    // Note: You should check if myId is the creator in the UI before calling this
    await _db.collection('rooms').doc(roomId).update({
      'members': FieldValue.arrayRemove([memberId])
    });
  }

  Future<void> deleteRoom(String roomId) async {
    try {
      await _db.collection('rooms').doc(roomId).delete();
    } catch (e) {
      print("Error deleting room: $e");
    }
  }

  Future<void> inviteFriendToRoom(String roomId, String friendId) async {
    await _db.collection('rooms').doc(roomId).update({
      'members': FieldValue.arrayUnion([friendId])
    });
  }

  Stream<QuerySnapshot> getMyRooms() {
    return _db.collection('rooms')
        .where('members', arrayContains: myId)
        .snapshots();
  }

  // --- GAME STATE MANAGEMENT ---

  /// Changes the selected game type in the lobby
  Future<void> selectGame(String roomId, String gameName) async {
    await _db.collection('rooms').doc(roomId).update({
      'activeGame': gameName,
      'gameState': 'lobby',
    });
  }

  /// Forces the game to stop and returns everyone to the lobby
  Future<void> stopGame(String roomId) async {
    await _db.collection('rooms').doc(roomId).update({
      'activeGame': null,
      'gameState': 'lobby',
      'gameData': null,
      'scores': {}, // Add this to reset points when the owner stops the game
    });
  }

  // --- GENERAL ACTIONS ---

  /// Used by all games to submit player interactions (votes, kills, saves, etc.)
// Update this part in your RoomService.dart
Future<void> submitAction({
  required String roomId,
  required String actionType,
  required String targetId,
}) async {
  try {
    if (actionType == 'vote') {
      // Day voting (already works)
      await _db.collection('rooms').doc(roomId).update({
        'gameData.votes.$myId': targetId
      });
    } else if (actionType == 'kill') {
      // NEW: Mafia kill voting (Each Mafia has their own choice)
      await _db.collection('rooms').doc(roomId).update({
        'gameData.mafiaKills.$myId': targetId
      });
    } else {
      // Doctor and Detective (still single actions)
      await _db.collection('rooms').doc(roomId).update({
        'gameData.actions.$actionType': targetId
      });
    }
  } catch (e) {
    print("Error: $e");
  }
}
}