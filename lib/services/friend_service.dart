import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FriendService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String myId = FirebaseAuth.instance.currentUser!.uid;

  // --- Send a friend request ---
  Future<void> sendFriendRequest(String targetUserId) async {
    if (myId == targetUserId) return;

    // 1. CHECK FOR DUPLICATES (Prevent Spam)
    // Check if I already sent one
    final sentQuery = await _db
        .collection('friend_requests')
        .where('from', isEqualTo: myId)
        .where('to', isEqualTo: targetUserId)
        .get();

    // Check if they already sent me one (Mutual check)
    final receivedQuery = await _db
        .collection('friend_requests')
        .where('from', isEqualTo: targetUserId)
        .where('to', isEqualTo: myId)
        .get();

    if (sentQuery.docs.isNotEmpty || receivedQuery.docs.isNotEmpty) {
      // Request already exists (pending or accepted)
      return; 
    }

    // 2. SEND REQUEST
    await _db.collection('friend_requests').add({
      'from': myId,
      'to': targetUserId,
      'status': 'pending',
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // --- Accept a friend request ---
  Future<void> acceptRequest(String requestId, String fromUserId) async {
    // USE A BATCH: Ensures all 3 updates happen together or fail together
    WriteBatch batch = _db.batch();

    // 1. Set request status to 'accepted'
    DocumentReference requestRef = _db.collection('friend_requests').doc(requestId);
    batch.update(requestRef, {'status': 'accepted'});

    // 2. Add sender to MY friends list
    DocumentReference myRef = _db.collection('users').doc(myId);
    batch.update(myRef, {
      'friends': FieldValue.arrayUnion([fromUserId])
    });

    // 3. Add ME to SENDER'S friends list 
    // NOTE: This usually requires a Cloud Function or open Security Rules!
    DocumentReference senderRef = _db.collection('users').doc(fromUserId);
    batch.update(senderRef, {
      'friends': FieldValue.arrayUnion([myId])
    });

    // Commit all changes
    await batch.commit();
  }
  Future<void> removeFriend(String friendId) async {
    WriteBatch batch = _db.batch();

    // 1. Remove them from MY friends list
    DocumentReference myRef = _db.collection('users').doc(myId);
    batch.update(myRef, {
      'friends': FieldValue.arrayRemove([friendId])
    });

    // 2. Remove ME from THEIR friends list
    // (Ensure your security rules allow this, similar to acceptRequest)
    DocumentReference friendRef = _db.collection('users').doc(friendId);
    batch.update(friendRef, {
      'friends': FieldValue.arrayRemove([myId])
    });
var query1 = await _db.collection('friend_requests')
        .where('from', isEqualTo: myId)
        .where('to', isEqualTo: friendId)
        .get();

    // Check Direction B: Friend -> Me
    var query2 = await _db.collection('friend_requests')
        .where('from', isEqualTo: friendId)
        .where('to', isEqualTo: myId)
        .get();

    // Add deletions to batch
    for (var doc in query1.docs) {
      batch.delete(doc.reference);
    }
    for (var doc in query2.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}