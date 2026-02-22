import 'dart:math'; // --- 1. IMPORT MATH ---
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Ensures every authenticated user has a document in Firestore
  Future<void> _ensureProfileCreated(User user, {String? username}) async {
    final userDoc = await _db.collection('users').doc(user.uid).get();
    
    if (!userDoc.exists) {
      // --- 2. GENERATE 5-DIGIT ID ---
      // 10000 + (0 to 89999) = 10000 to 99999
      String shortId = (10000 + Random().nextInt(90000)).toString();

      await _db.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'username': username ?? user.displayName ?? "New User",
        'email': user.email,
        'shortId': shortId, // --- 3. SAVE ID ---
        'friends': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<UserCredential> signUp(String email, String password, String username) async {
    UserCredential res = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    await _ensureProfileCreated(res.user!, username: username);
    return res;
  }

  Future<UserCredential> login(String email, String password) async {
    UserCredential res = await _auth.signInWithEmailAndPassword(email: email, password: password);
    // We check this here too, just in case an old user doesn't have a profile yet
    await _ensureProfileCreated(res.user!);
    return res;
  }

  Future<UserCredential?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return null;
    
    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    
    UserCredential res = await _auth.signInWithCredential(credential);
    // This ensures Google users also get a 5-digit ID
    await _ensureProfileCreated(res.user!);
    return res;
  }
Future<void> signOut() async {
    try {
      // This is line 59 where the crash happens.
      // We wrap it in 'try' so if it crashes, we catch it.
      await GoogleSignIn().signOut();
    } catch (e) {
      // We explicitly ignore the error here.
      // This prints the error to the console but allows the app to keep running.
      print("Google Sign In Error (Ignored): $e");
    }

    // Now this line will ALWAYS run, even if Google crashed above.
    await _auth.signOut();
  }
}