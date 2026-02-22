import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'dart:ui';

// --- SERVICE & PROVIDER IMPORTS ---
import '../services/friend_service.dart';
import '../providers/language_provider.dart';

class FriendRequestsView extends StatefulWidget {
  const FriendRequestsView({super.key});

  @override
  State<FriendRequestsView> createState() => _FriendRequestsViewState();
}

class _FriendRequestsViewState extends State<FriendRequestsView> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text("Please log in", style: TextStyle(color: Colors.white)));

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27), // Deep Navy background
      body: Stack(
        children: [
          _buildAnimatedBackground(), // Consistent background orbs
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildGlassAppBar(lp),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('friend_requests')
                    .where('to', isEqualTo: user.uid)
                    .where('status', isEqualTo: 'pending')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SliverToBoxAdapter(child: SizedBox());
                  
                  if (snapshot.data!.docs.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(lp, Icons.notifications_off_outlined, 'no_requests'),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          var doc = snapshot.data!.docs[index];
                          var data = doc.data() as Map<String, dynamic>;
                          String fromId = data['from'] ?? 'Unknown';

                          return _buildRequestCard(context, fromId, doc.id, lp, doc.reference);
                        },
                        childCount: snapshot.data!.docs.length,
                      ),
                    ),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)), // Space for NavBar
            ],
          ),
        ],
      ),
    );
  }

  // Consistent Glass App Bar
  Widget _buildGlassAppBar(LanguageProvider lp) {
    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      pinned: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Text(
                lp.translate('requests'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Consistent Animated Background
  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              top: 100 + (_pulseController.value * 50),
              left: -50,
              child: _buildOrb(250, Colors.blue.withOpacity(0.1)),
            ),
            Positioned(
              bottom: 200,
              right: -50,
              child: _buildOrb(300, Colors.purple.withOpacity(0.08)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, Colors.transparent]),
      ),
    );
  }

  // Glassmorphism Request Card
  Widget _buildRequestCard(BuildContext context, String fromId, String docId, LanguageProvider lp, DocumentReference ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: Colors.blueAccent.withOpacity(0.2),
                  child: const Icon(Icons.person_rounded, color: Colors.blueAccent),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance.collection('users').doc(fromId).get(),
                        builder: (context, userSnap) {
                          String name = userSnap.hasData && userSnap.data!.exists
                              ? (userSnap.data!['username'] ?? "User")
                              : "...";
                          return Text(
                            name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          );
                        },
                      ),
                      Text(
                        lp.translate('sent_request'),
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _circleActionBtn(Icons.check, Colors.green, () => FriendService().acceptRequest(docId, fromId)),
                const SizedBox(width: 10),
                _circleActionBtn(Icons.close, Colors.redAccent, () => ref.delete()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleActionBtn(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          shape: BoxShape.circle,
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildEmptyState(LanguageProvider lp, IconData icon, String translationKey) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.white10),
          const SizedBox(height: 20),
          Text(
            lp.translate(translationKey),
            style: const TextStyle(color: Colors.white38, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}