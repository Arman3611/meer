import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../services/friend_service.dart';
import '../providers/language_provider.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late AnimationController _pulseController;
  String _searchQuery = "";
  final String myId = FirebaseAuth.instance.currentUser!.uid;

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
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Access Language Provider
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      extendBodyBehindAppBar: true,
      appBar: _buildGlassAppBar(lp),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: _buildGlassSearchInput(lp),
                ),
                Expanded(
                  child: _searchQuery.isEmpty
                      ? _buildEmptyState(lp)
                      : StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('users')
                              .where('shortId', isEqualTo: _searchQuery)
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
                            }

                            final docs = (snapshot.data?.docs ?? [])
                                .where((doc) => doc.id != myId)
                                .toList();

                            if (docs.isEmpty) {
                              return Center(
                                child: Text(lp.translate('no_users_found'), 
                                style: const TextStyle(color: Colors.white38, fontWeight: FontWeight.bold)),
                              );
                            }

                            return ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              itemCount: docs.length,
                              itemBuilder: (context, index) {
                                var userData = docs[index].data() as Map<String, dynamic>;
                                String userId = docs[index].id;
                                String shortId = userData['shortId'] ?? "---";

                                return _buildUserCard(userData, userId, shortId, lp);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildGlassAppBar(LanguageProvider lp) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      title: Text(lp.translate('add_friend'), 
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1)),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
    );
  }

  Widget _buildGlassSearchInput(LanguageProvider lp) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: TextField(
            controller: _searchController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              // Translated Hint Text
              hintText: lp.translate('search_hint') ?? "Search by ID...",
              hintStyle: const TextStyle(color: Colors.white24),
              prefixIcon: const Icon(Icons.search_rounded, color: Colors.blueAccent),
              suffixIcon: _searchQuery.isNotEmpty 
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white38),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = "");
                      },
                    ) 
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 15),
            ),
            onChanged: (value) => setState(() => _searchQuery = value.trim()),
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> userData, String userId, String shortId, LanguageProvider lp) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: ListTile(
              leading: CircleAvatar(
                radius: 25,
                backgroundColor: Colors.blueAccent.withOpacity(0.1),
                child: const Icon(Icons.person_rounded, color: Colors.blueAccent),
              ),
              title: Text(userData['username'] ?? "User", 
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text("ID: #$shortId", 
                  style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
              trailing: _buildActionButton(userId, lp),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(String targetUserId, LanguageProvider lp) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(myId).snapshots(),
      builder: (context, userSnap) {
        if (!userSnap.hasData) return const SizedBox();

        List<dynamic> myFriends = userSnap.data!['friends'] ?? [];
        if (myFriends.contains(targetUserId)) {
          return const Icon(Icons.check_circle_rounded, color: Colors.greenAccent);
        }

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('friend_requests')
              .where('from', isEqualTo: myId)
              .where('to', isEqualTo: targetUserId)
              .where('status', isEqualTo: 'pending')
              .snapshots(),
          builder: (context, reqSnap) {
            if (reqSnap.hasData && reqSnap.data!.docs.isNotEmpty) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                // Translated "Pending"
                child: Text(lp.translate('pending') ?? "Pending", 
                  style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
              );
            }

            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                await FriendService().sendFriendRequest(targetUserId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(lp.translate('request_sent'))),
                  );
                }
              },
              // Translated "Add"
              child: Text(lp.translate('add')),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState(LanguageProvider lp) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_search_rounded, size: 80, color: Colors.white.withOpacity(0.05)),
          const SizedBox(height: 16),
          // Translated empty state message
          Text(lp.translate('search_instruction') ?? "Enter ID to find friends", 
              style: const TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              top: 150 + (_pulseController.value * 40),
              right: -50,
              child: _buildOrb(250, Colors.purple.withOpacity(0.1)),
            ),
            Positioned(
              bottom: 100,
              left: -50,
              child: _buildOrb(200, Colors.blue.withOpacity(0.1)),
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
}