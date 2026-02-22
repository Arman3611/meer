import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:xezani/pages/MathLabPage.dart' show MathLabPage;
import 'dart:ui';

// Pages & Services
import 'knowledge_games_page.dart';
import 'room_page.dart';
import 'profile_page.dart';
import 'search_page.dart';
import 'puzzle_games_page.dart';
import 'friend_requests_page.dart';
import '../services/friend_service.dart';
import '../services/room_service.dart';
import '../providers/language_provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _fabController;
  late AnimationController _pulseController;

  final List<Widget> _pages = [
    const RoomsView(),
    const FriendRequestsView(), // Ensure this class exists in your friend_requests_page.dart
    const ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    )..forward();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _fabController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      extendBody: true,
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          IndexedStack(
            index: _selectedIndex,
            children: _pages,
          ),
        ],
      ),
      bottomNavigationBar: _buildFloatingNavBar(lp),
      floatingActionButton: _buildFab(lp),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Container(color: const Color(0xFF0A0E27)),
            Positioned(
              top: -50 + (_pulseController.value * 30),
              right: -50,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Colors.purple.withOpacity(0.1), Colors.transparent],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFloatingNavBar(LanguageProvider lp) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.grid_view_rounded, lp.translate('rooms')),
                _buildNavItem(1, Icons.group_rounded, lp.translate('requests')),
                _buildNavItem(2, Icons.person_rounded, lp.translate('profile')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blueAccent.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.blueAccent : Colors.white60, size: 24),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
            ]
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(LanguageProvider lp) {
    if (_selectedIndex == 2) return null;
    return FloatingActionButton.extended(
      backgroundColor: Colors.blueAccent,
      onPressed: () {
        if (_selectedIndex == 0) {
          _showCreateRoomDialog(context, lp);
        } else {
          Navigator.push(context, MaterialPageRoute(builder: (c) => const SearchPage()));
        }
      },
      icon: Icon(_selectedIndex == 0 ? Icons.add : Icons.person_add),
      label: Text(lp.translate(_selectedIndex == 0 ? 'new_room' : 'add_friend')),
    );
  }

  void _showCreateRoomDialog(BuildContext context, LanguageProvider lp) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F3A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(lp.translate('create_room'), style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: lp.translate('room_name_hint'),
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(lp.translate('cancel'))),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await RoomService().createRoom(controller.text.trim());
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: Text(lp.translate('create')),
          )
        ],
      ),
    );
  }
}

// --- ROOMS VIEW ---
class RoomsView extends StatelessWidget {
  const RoomsView({super.key});

  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 120,
          floating: true,
          backgroundColor: Colors.transparent,
          flexibleSpace: FlexibleSpaceBar(
            titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
            title: Text(lp.translate('rooms'), 
              style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionLabel(lp.translate('discover')),
                const SizedBox(height: 15),
                SizedBox(height: 160, child: _DiscoverCarousel(lp: lp)),
                const SizedBox(height: 30),
                _buildSectionLabel(lp.translate('my_rooms')),
                const SizedBox(height: 15),
              ],
            ),
          ),
        ),
        StreamBuilder<QuerySnapshot>(
          stream: RoomService().getMyRooms(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()));
            final docs = snapshot.data!.docs;
            
            if (docs.isEmpty) return SliverToBoxAdapter(child: _buildEmptyState(lp, Icons.meeting_room, 'no_rooms'));

            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _isMobile(context) ? 1 : 2,
                  mainAxisExtent: 90,
                  crossAxisSpacing: 15,
                  mainAxisSpacing: 15,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _RoomCard(roomDoc: docs[index], lp: lp),
                  childCount: docs.length,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(text.toUpperCase(), 
      style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 13));
  }

  // FIXED: Added _buildEmptyState method inside RoomsView or as a global helper
  Widget _buildEmptyState(LanguageProvider lp, IconData icon, String key) {
    return Padding(
      padding: const EdgeInsets.only(top: 50),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 60, color: Colors.white24),
            const SizedBox(height: 16),
            Text(lp.translate(key), style: const TextStyle(color: Colors.white38)),
          ],
        ),
      ),
    );
  }
}

// --- DISCOVER CAROUSEL ---
class _DiscoverCarousel extends StatelessWidget {
  final LanguageProvider lp;
  const _DiscoverCarousel({required this.lp});

  @override
  Widget build(BuildContext context) {
final categories = [
  {'name': lp.translate('puzzle'), 'icon': Icons.extension_rounded, 'color': const Color(0xFF4ECDC4)}, // Soft Teal
  {'name': lp.translate('knowledge'), 'icon': Icons.psychology_rounded, 'color': const Color(0xFFA29BFE)}, // Soft Lavender
  {'name': lp.translate('math_lab'), 'icon': Icons.functions_rounded, 'color': const Color(0xFFFAB1A0)}, // Soft Coral
];
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final cat = categories[index];
        return GestureDetector(
          onTap: () {
            if (index == 0) Navigator.push(context, MaterialPageRoute(builder: (c) => const PuzzleGamesPage()));
            if (index == 1) Navigator.push(context, MaterialPageRoute(builder: (c) => const KnowledgeGamesPage()));
            if (index == 2) Navigator.push(context, MaterialPageRoute(builder: (c) => const MathLabPage()));
          },
          child: Container(
            width: 140,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [(cat['color'] as Color).withOpacity(0.8), (cat['color'] as Color).withOpacity(0.4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(cat['icon'] as IconData, color: Colors.white, size: 32),
                const SizedBox(height: 10),
                Text(cat['name'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        );
      },
    );
  }
}

// --- ROOM CARD ---
class _RoomCard extends StatelessWidget {
  final QueryDocumentSnapshot roomDoc;
  final LanguageProvider lp;
  const _RoomCard({required this.roomDoc, required this.lp});

  @override
  Widget build(BuildContext context) {
    final data = roomDoc.data() as Map<String, dynamic>;
    final isPlaying = data['gameState'] == 'playing';

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: ListTile(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => RoomDetailsPage(roomId: roomDoc.id, roomName: data['roomName']))),
            leading: CircleAvatar(
              backgroundColor: isPlaying ? Colors.orange : Colors.blueAccent,
              child: const Icon(Icons.meeting_room, color: Colors.white),
            ),
            title: Text(data['roomName'] ?? 'Room', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            subtitle: Text("${(data['members'] as List?)?.length ?? 0} Members", style: const TextStyle(color: Colors.white38)),
            trailing: isPlaying ? const Icon(Icons.play_circle, color: Colors.orange) : const Icon(Icons.chevron_right, color: Colors.white24),
          ),
        ),
      ),
    );
  }
}