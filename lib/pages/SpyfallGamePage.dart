import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../services/room_service.dart';
import '../services/spyfall_service.dart';

class SpyfallGamePage extends StatefulWidget {
  final String roomId;
  final String myId;

  const SpyfallGamePage({super.key, required this.roomId, required this.myId});

  @override
  State<SpyfallGamePage> createState() => _SpyfallGamePageState();
}

class _SpyfallGamePageState extends State<SpyfallGamePage> {
  Timer? _timer;
  int _secondsRemaining = 480;
  Timestamp? _lastTimestamp;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncTimerWithServer(Timestamp? serverStartTime) {
    if (serverStartTime == null) return;
    if (_lastTimestamp == null || _lastTimestamp != serverStartTime) {
      _lastTimestamp = serverStartTime;
      _timer?.cancel();
      _timer = null;

      Future.microtask(() {
        if (!mounted) return;
        final start = serverStartTime.toDate();
        final now = DateTime.now();
        final diff = now.difference(start).inSeconds;

        setState(() {
          _secondsRemaining = (480 - diff).clamp(0, 480);
        });

        _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!mounted) { timer.cancel(); return; }
          if (_secondsRemaining > 0) {
            setState(() => _secondsRemaining--);
          } else {
            timer.cancel();
          }
        });
      });
    }
  }

  String _formatTime(int seconds) {
    final m = (seconds / 60).floor();
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final lp = context.watch<LanguageProvider>();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (!snapshot.data!.exists) return const Scaffold(body: Center(child: Text("Room Closed")));

        var roomData = snapshot.data!.data() as Map<String, dynamic>;
        var gameData = roomData['gameData'] ?? {};
        var gameState = roomData['gameState'];
        Map<String, dynamic> currentVotes = Map<String, dynamic>.from(gameData['votes'] ?? {});
        Map<String, dynamic> currentScores = Map<String, dynamic>.from(roomData['scores'] ?? {});
        List<dynamic> members = roomData['members'] ?? [];

        if (gameState != 'playing') {
          _timer?.cancel();
        }

        if (gameState == 'finished') {
          return _buildWinnerScreen(context, gameData['winner'], roomData['createdBy'] == widget.myId, lp, currentScores, members);
        }

        bool isSpy = gameData['spyId'] == widget.myId;
        String combinedDisplayName = "${gameData['location_en'] ?? 'Unknown'} / ${gameData['location_ku'] ?? 'نەزانراو'}";

        _syncTimerWithServer(gameData['startTime'] as Timestamp?);

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            elevation: 0,
            backgroundColor: Colors.transparent,
            title: Text(lp.translate('spyfall'),
                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            centerTitle: true,
          ),
          body: Column(
            children: [
              _buildTimerWidget(isSpy),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      _buildRoleSection(isSpy, lp),
                      const SizedBox(height: 20),
                      _buildLocationSection(isSpy, combinedDisplayName, lp),
                      const SizedBox(height: 32),
                      
                      // Members list to vote
                      _buildVotingSection(members, currentVotes, lp),
                    ],
                  ),
                ),
              ),
              _buildBottomControls(roomData, lp),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVotingSection(List<dynamic> members, Map<String, dynamic> currentVotes, LanguageProvider lp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lp.translate('vote_the_spy'), 
          style: TextStyle(color: Colors.grey[800], fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 16),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: members.length,
          itemBuilder: (context, index) {
            String mId = members[index];
            bool isMe = mId == widget.myId;
            bool iVotedForThem = currentVotes[widget.myId] == mId;
            int totalVotes = currentVotes.values.where((v) => v == mId).length;

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(mId).get(),
              builder: (context, snap) {
                String name = snap.hasData ? (snap.data!['username'] ?? "...") : "...";
                return Card(
                  elevation: iVotedForThem ? 4 : 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: BorderSide(color: iVotedForThem ? Colors.redAccent : Colors.black12, width: iVotedForThem ? 2 : 1),
                  ),
                  child: ListTile(
                    onTap: isMe ? null : () => RoomService().submitAction(roomId: widget.roomId, actionType: 'vote', targetId: mId),
                    leading: CircleAvatar(
                      backgroundColor: iVotedForThem ? Colors.redAccent : Colors.blue.withOpacity(0.1),
                      child: Icon(isMe ? Icons.face : Icons.person, color: iVotedForThem ? Colors.white : Colors.blue),
                    ),
                    title: Text(isMe ? "$name (${lp.translate('me')})" : name, 
                      style: TextStyle(fontWeight: FontWeight.bold, color: iVotedForThem ? Colors.redAccent : Colors.black87)),
                    trailing: totalVotes > 0 ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                      child: Text("$totalVotes ${lp.translate('votes')}", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                    ) : null,
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildTimerWidget(bool isSpy) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(25)),
      child: Text(_formatTime(_secondsRemaining),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.blue, fontFamily: 'monospace')),
    );
  }

  Widget _buildRoleSection(bool isSpy, LanguageProvider lp) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: isSpy ? [Colors.red[800]!, Colors.red[900]!] : [Colors.green[700]!, Colors.green[800]!]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Text(isSpy ? lp.translate('spy').toUpperCase() : lp.translate('agent').toUpperCase(), 
            style: const TextStyle(fontSize: 36, color: Colors.white, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(isSpy ? lp.translate('spy_desc') : lp.translate('agent_desc'), 
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildLocationSection(bool isSpy, String combinedName, LanguageProvider lp) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.black12)),
      child: Column(
        children: [
          Text(lp.translate('location'), style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(isSpy ? "???" : combinedName, 
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87)),
        ],
      ),
    );
  }

  Widget _buildBottomControls(Map<String, dynamic> roomData, LanguageProvider lp) {
    bool isOwner = roomData['createdBy'] == widget.myId;
    if (!isOwner) return const SizedBox(height: 20);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange[800], 
          minimumSize: const Size(double.infinity, 55), 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
        ),
        onPressed: () => SpyfallService().endGameByVote(widget.roomId),
        child: Text(lp.translate('end_round_voting'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
      ),
    );
  }

  Widget _buildWinnerScreen(BuildContext context, String? winnerKey, bool isOwner, LanguageProvider lp, Map scores, List<dynamic> members) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.emoji_events, size: 100, color: Colors.amber),
              const SizedBox(height: 16),
              Text(lp.translate(winnerKey ?? 'game_over'), style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 40),
              Text(lp.translate('leaderboard').toUpperCase(), style: const TextStyle(color: Colors.amber, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Column(
                  children: scores.entries.map((e) => FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance.collection('users').doc(e.key).get(),
                    builder: (context, snap) {
                      String name = snap.hasData ? (snap.data!['username'] ?? "...") : "...";
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(name, style: const TextStyle(color: Colors.white, fontSize: 18)),
                            Text("${e.value} pts", style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      );
                    },
                  )).toList(),
                ),
              ),
              const SizedBox(height: 50),
              if (isOwner) ...[
                ElevatedButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(lp.translate('next_round')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(250, 55),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: () => SpyfallService().nextSpyfallRound(widget.roomId, members),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => RoomService().stopGame(widget.roomId),
                  child: Text(lp.translate('back_to_lobby'), style: const TextStyle(color: Colors.redAccent)),
                ),
              ] else
                Text(lp.translate('waiting_for_owner'), style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
      ),
    );
  }
}