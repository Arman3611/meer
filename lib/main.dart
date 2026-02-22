import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:xezani/services/MathLabService.dart';

// --- YOUR IMPORTS ---
import 'firebase_options.dart';
import 'pages/login_page.dart'; // Make sure these files exist
import 'pages/home_page.dart';  // Make sure these files exist
import 'providers/language_provider.dart'; // Make sure this exists

// ==========================================
// 1. AUTH SERVICE (Logic)
// ==========================================
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Ensures every authenticated user has a document in Firestore
  Future<void> _ensureProfileCreated(User user, {String? username}) async {
    final userDoc = await _db.collection('users').doc(user.uid).get();

    if (!userDoc.exists) {
      // Generate 5-digit ID: 10000 + (0 to 89999)
      String shortId = (10000 + Random().nextInt(90000)).toString();

      await _db.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'username': username ?? user.displayName ?? "New User",
        'email': user.email,
        'shortId': shortId,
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
    await _ensureProfileCreated(res.user!);
    return res;
  }

  Future<UserCredential?> signInWithGoogle() async {
    // NOTE: For Web, ensure you have set up the OAuth Client ID in Google Cloud Console
    final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    UserCredential res = await _auth.signInWithCredential(credential);
    await _ensureProfileCreated(res.user!);
    return res;
  }

  Future<void> signOut() async {
    await MathLabService.clearAllScores();
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }
}

// ==========================================
// 2. MAIN ENTRY POINT
// ==========================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Flutter Web App', // Good for browser tab title
      locale: const Locale('en'),
      supportedLocales: const [
        Locale('en'),
        Locale('ku'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueAccent,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      ),
      // --- CRITICAL FIX: Defined Routes ---
      routes: {
        // We map '/login' to AuthGate so it checks the user status automatically
        '/login': (context) => const AuthGate(),
        '/home': (context) => const HomePage(),
      },
     // home: const AnimatedSplashScreen(), // Commented out
      home: const AuthGate(), // Point directly to AuthGate
    );
  }
}

// ==========================================
// 3. ANIMATED SPLASH SCREEN
// ==========================================
class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key});

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );

    _controller.forward();

    // After animation, navigate to AuthGate
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const AuthGate(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 800),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaleTransition(
              scale: _scaleAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                // Ensure this asset exists in your pubspec.yaml
                child: Image.asset('assets/logo1.png', width: 160), 
              ),
            ),
            const SizedBox(height: 50),
            const SizedBox(
              width: 100,
              child: LinearProgressIndicator(
                borderRadius: BorderRadius.all(Radius.circular(10)),
                color: Colors.blueAccent,
                backgroundColor: Color(0xFFF0F0F0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 4. AUTH GATE (Session Manager)
// ==========================================
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. Loading state (prevents flash of login screen)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        // 2. User is logged in -> Go to Home
        if (snapshot.hasData) {
          return const HomePage();
        }
        // 3. User is logged out -> Go to Login
        return const LoginPage();
      },
    );
  }
}