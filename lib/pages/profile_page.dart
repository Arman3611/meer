import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../services/auth_service.dart';
import '../services/friend_service.dart';
import '../providers/language_provider.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with TickerProviderStateMixin {
  final User? user = FirebaseAuth.instance.currentUser;
  final TextEditingController _nameController = TextEditingController();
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
    _nameController.dispose();
    super.dispose();
  }

  // --- DATA FETCHING ---
  Future<List<Map<String, dynamic>>> fetchFriendsData(List<dynamic> friendIds) async {
    if (friendIds.isEmpty) return [];
    List<Future<DocumentSnapshot>> futures = friendIds
        .map((id) => FirebaseFirestore.instance.collection('users').doc(id).get())
        .toList();
    List<DocumentSnapshot> snapshots = await Future.wait(futures);
    return snapshots
        .where((doc) => doc.exists)
        .map((doc) {
          var data = doc.data() as Map<String, dynamic>;
          data['uid'] = doc.id;
          return data;
        })
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(user?.uid).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || !snapshot.data!.exists) return const Center(child: Text("User not found", style: TextStyle(color: Colors.white)));

              var userData = snapshot.data!.data() as Map<String, dynamic>;
              List<dynamic> friendIds = userData['friends'] ?? [];
              String currentUsername = userData['username'] ?? "User";
              String shortId = userData['shortId'] ?? "---";

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(currentUsername, shortId, lp),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeader(lp.translate('settings'), Icons.settings_rounded),
                          _buildGlassCard(
                            child: _buildSettingTile(
                              icon: Icons.language_rounded,
                              color: Colors.orangeAccent,
                              title: lp.translate('change_lang'),
                              trailing: Theme(
                                data: Theme.of(context).copyWith(canvasColor: const Color(0xFF1A1F3A)),
                                child: DropdownButton<String>(
                                  value: lp.currentLocale.languageCode,
                                  underline: const SizedBox(),
                                  dropdownColor: const Color(0xFF1A1F3A),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  items: const [
                                    DropdownMenuItem(value: 'en', child: Text("English")),
                                    DropdownMenuItem(value: 'ku', child: Text("کوردی")),
                                  ],
                                  onChanged: (val) { if (val != null) lp.setLanguage(val); },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          _sectionHeader(lp.translate('my_friends'), Icons.people_alt_rounded),
                          _buildFriendsList(friendIds, lp),
                          const SizedBox(height: 120), // Padding for Bottom Nav
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ============ UI COMPONENTS ============

  Widget _buildSliverAppBar(String username, String shortId, LanguageProvider lp) {
    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      stretch: true,
      backgroundColor: const Color(0xFF0A0E27),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _buildGlassIconButton(Icons.logout_rounded, Colors.redAccent, () => _handleLogout(lp)),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
        background: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.blueAccent.withOpacity(0.2), Colors.transparent],
                  ),
                ),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                _buildAvatar(shortId),
                const SizedBox(height: 16),
                Text(username, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                _buildIdChip(shortId),
                const SizedBox(height: 16),
                _buildEditButton(username, lp),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(String shortId) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.blueAccent.withOpacity(0.5), width: 2),
        boxShadow: [BoxShadow(color: Colors.blueAccent.withOpacity(0.2), blurRadius: 20, spreadRadius: 5)],
      ),
      child: const CircleAvatar(
        radius: 50,
        backgroundColor: Colors.white,
        child: Icon(Icons.person_rounded, size: 60, color: Color(0xFF0A0E27)),
      ),
    );
  }

  Widget _buildIdChip(String shortId) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
      child: Text("ID: #$shortId", style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1)),
    );
  }

  Widget _buildEditButton(String name, LanguageProvider lp) {
    return TextButton.icon(
      onPressed: () => _showUpdateNameSheet(name, lp),
      icon: const Icon(Icons.edit_rounded, size: 16, color: Colors.white70),
      label: Text(lp.translate('edit_name'), style: const TextStyle(color: Colors.white70, fontSize: 13)),
      style: TextButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.05), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    );
  }

  Widget _buildFriendsList(List<dynamic> friendIds, LanguageProvider lp) {
    return _buildGlassCard(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: fetchFriendsData(friendIds),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
          if (!snap.hasData || snap.data!.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(40),
              child: Center(child: Text(lp.translate('no_friends_yet'), style: const TextStyle(color: Colors.white24))),
            );
          }
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: snap.data!.length,
            separatorBuilder: (c, i) => Divider(height: 1, color: Colors.white.withOpacity(0.05), indent: 70),
            itemBuilder: (context, index) {
              final friend = snap.data![index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blueAccent.withOpacity(0.1),
                  child: Text(friend['username']?[0].toUpperCase() ?? "?", style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
                ),
                title: Text(friend['username'] ?? "User", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text("#${friend['shortId']}", style: const TextStyle(color: Colors.white24, fontSize: 12)),
                trailing: IconButton(
                  icon: const Icon(Icons.person_remove_rounded, color: Colors.redAccent, size: 20),
                  onPressed: () => _confirmDeleteFriend(context, friend['uid'], friend['username'], lp),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ============ HELPERS ============

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(top: 100, right: -50, child: _buildOrb(200, Colors.blueAccent.withOpacity(0.1))),
            Positioned(bottom: 100, left: -50, child: _buildOrb(250, Colors.purpleAccent.withOpacity(0.05))),
          ],
        );
      },
    );
  }

  Widget _buildOrb(double size, Color color) {
    return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [color, Colors.transparent])));
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: Colors.blueAccent, size: 18),
          const SizedBox(width: 8),
          Text(title.toUpperCase(), style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        ],
      ),
    );
  }

  Widget _buildSettingTile({required IconData icon, required Color color, required String title, required Widget trailing}) {
    return ListTile(
      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 20)),
      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
      trailing: trailing,
    );
  }

  Widget _buildGlassIconButton(IconData icon, Color color, VoidCallback onTap) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withOpacity(0.1))),
          child: IconButton(icon: Icon(icon, color: color, size: 20), onPressed: onTap),
        ),
      ),
    );
  }

  // ============ ACTIONS ============

  void _handleLogout(LanguageProvider lp) async {
    try {
      await AuthService().signOut();
      if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    } catch (e) {
      debugPrint("Logout error: $e");
    }
  }

  void _showUpdateNameSheet(String currentName, LanguageProvider lp) {
    _nameController.text = currentName;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildGlassCard(
        child: Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 24, left: 24, right: 24, top: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 24),
              Text(lp.translate('update_username'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.05),
                  prefixIcon: const Icon(Icons.person_rounded, color: Colors.blueAccent),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () async {
                    if (_nameController.text.trim().isNotEmpty) {
                      await FirebaseFirestore.instance.collection('users').doc(user?.uid).update({'username': _nameController.text.trim()});
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: Text(lp.translate('save_changes'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteFriend(BuildContext context, String friendId, String friendName, LanguageProvider lp) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F3A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(lp.translate('remove_friend'), style: const TextStyle(color: Colors.white)),
        content: Text("${lp.translate('remove_confirm')} $friendName?", style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(lp.translate('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await FriendService().removeFriend(friendId);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$friendName ${lp.translate('removed')}")));
            },
            child: Text(lp.translate('remove'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}