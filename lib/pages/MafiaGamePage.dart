import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/mafia_service.dart'; 
import '../services/room_service.dart';
import '../providers/language_provider.dart';

class MafiaGamePage extends StatelessWidget {
  final String roomId;
  const MafiaGamePage({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    final String myId = FirebaseAuth.instance.currentUser!.uid;
    final lp = context.watch<LanguageProvider>();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('rooms').doc(roomId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        
        var roomData = snapshot.data!.data() as Map<String, dynamic>;
        var gameData = roomData['gameData'] ?? {};
        var gameState = roomData['gameState'];
        Map<String, dynamic> roles = Map<String, dynamic>.from(gameData['roles'] ?? {});
        Map<String, dynamic> mafiaRanks = Map<String, dynamic>.from(gameData['mafiaRanks'] ?? {});
        List<dynamic> alivePlayers = gameData['alivePlayers'] ?? [];
        
        // --- DATA MAPS ---
        Map<String, dynamic> allVotes = Map<String, dynamic>.from(gameData['votes'] ?? {});
        Map<String, dynamic> mafiaKills = Map<String, dynamic>.from(gameData['mafiaKills'] ?? {});
        
        String myRole = roles[myId] ?? "Spectator";
        String phase = gameData['phase'] ?? "Night";
        List<dynamic> members = roomData['members'] ?? [];
        bool isOwner = roomData['createdBy'] == myId;
        bool amIAlive = alivePlayers.contains(myId);

        // --- HIERARCHY LOGIC: Find the current Mafia Leader ---
        String? currentLeaderId;
        int topRank = 999;
        mafiaRanks.forEach((uid, rank) {
          if (alivePlayers.contains(uid) && rank < topRank) {
            topRank = rank;
            currentLeaderId = uid;
          }
        });

        // --- TRACK ACTIONS ---
        var myCurrentVote = allVotes[myId];
        var myCurrentKillIntent = mafiaKills[myId]; 
        var leaderKillIntent = mafiaKills[currentLeaderId]; // The target that will actually die
        var currentSaveAction = gameData['actions']?['save'];
        var currentCheckAction = gameData['actions']?['check']; 
        bool detectiveHasActed = currentCheckAction != null;

        if (gameState == 'finished') {
          return _buildWinnerScreen(context, gameData['winner'], isOwner, lp, roomId);
        }

        return Scaffold(
          backgroundColor: phase == "Night" ? Colors.blueGrey[900] : Colors.grey[100],
          appBar: AppBar(
            title: Text("${lp.translate('mafia')} - ${lp.translate(phase.toLowerCase() + '_phase')}"),
            backgroundColor: phase == "Night" ? Colors.black : Colors.blueAccent,
            foregroundColor: Colors.white,
            actions: [
              if (isOwner)
                TextButton.icon(
                  onPressed: () => MafiaService().switchPhase(roomId, phase),
                  icon: const Icon(Icons.sync, color: Colors.white),
                  label: Text(lp.translate('next_phase'), style: const TextStyle(color: Colors.white)),
                )
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              children: [
                if (gameData['lastEvent'] != null)
                  _buildEventBanner(gameData['lastEvent'], phase, lp),

                // Show Hierarchy Badge for Mafia Members
                if (myRole == "Mafia" && amIAlive)
                  _buildMafiaStatusBanner(lp, mafiaRanks[myId], currentLeaderId == myId),

                _buildRoleCard(myRole, phase, amIAlive, lp),
                
                if (phase == "Day" && amIAlive)
                  _buildSkipButton(context, roomId, myCurrentVote, allVotes, lp),

                const Divider(),
                _buildInstructionText(phase, myRole, amIAlive, lp),
                
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: members.length,
                  itemBuilder: (context, index) {
                    String targetId = members[index];
                    bool targetIsAlive = alivePlayers.contains(targetId);
                    bool isMe = targetId == myId;
                    
                    String targetRole = roles[targetId] ?? "";
                    bool isFellowMafia = (myRole == "Mafia" && targetRole == "Mafia" && !isMe);
                    int? targetRank = mafiaRanks[targetId];

                    // Highlight logic: Yellow for YOUR vote, Gold for LEADER'S vote (if you are Mafia)
                    bool isLeaderTarget = (myRole == "Mafia" && phase == "Night" && leaderKillIntent == targetId);
                    bool isMyTarget = (phase == "Day" && myCurrentVote == targetId) ||
                                     (phase == "Night" && myRole == "Mafia" && myCurrentKillIntent == targetId) ||
                                     (phase == "Night" && myRole == "Doctor" && currentSaveAction == targetId) ||
                                     (phase == "Night" && myRole == "Detective" && currentCheckAction == targetId);

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('users').doc(targetId).get(),
                      builder: (context, userSnap) {
                        if (!userSnap.hasData) return const SizedBox();
                        String name = userSnap.data!['username'] ?? "User";

                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          shape: RoundedRectangleBorder(
                            side: isLeaderTarget
                                ? const BorderSide(color: Colors.amber, width: 3) // Gold for Leader's choice
                                : isMyTarget 
                                    ? const BorderSide(color: Colors.yellowAccent, width: 2) 
                                    : (isFellowMafia ? const BorderSide(color: Colors.redAccent, width: 1) : BorderSide.none), 
                            borderRadius: BorderRadius.circular(12),
                          ),
                          color: !targetIsAlive
                              ? Colors.black26
                              : (phase == "Night" ? Colors.grey[850] : Colors.white),
                          child: ListTile(
                            leading: Stack(
                              children: [
                                CircleAvatar(
                                  backgroundColor: targetIsAlive ? Colors.blue.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                                  child: Icon(
                                    isMe ? Icons.face : (targetIsAlive ? Icons.person : Icons.person_off),
                                    color: isMe ? Colors.purpleAccent : (targetIsAlive ? Colors.blue : Colors.red),
                                  ),
                                ),
                                if (isFellowMafia)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: targetRank == 1 ? Colors.amber : Colors.red, 
                                        shape: BoxShape.circle
                                      ),
                                      child: Icon(targetRank == 1 ? Icons.star : Icons.group, size: 10, color: Colors.white),
                                    ),
                                  ),
                              ],
                            ),
                            title: Text(
                              isMe ? "$name (${lp.translate('me')})" : name + (targetIsAlive ? "" : " (${lp.translate('dead')})"),
                              style: TextStyle(
                                fontWeight: isMe || isFellowMafia ? FontWeight.bold : FontWeight.w600,
                                color: isFellowMafia 
                                    ? (targetRank == 1 ? Colors.amber : Colors.redAccent) 
                                    : (targetIsAlive ? (phase == "Night" ? Colors.white : Colors.black87) : Colors.grey),
                                decoration: targetIsAlive ? null : TextDecoration.lineThrough
                              )
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (phase == "Day" && targetIsAlive) _buildVoteCount(targetId, allVotes, lp),
                                if (isFellowMafia) 
                                  Text("${lp.translate('mafia')} #$targetRank", 
                                    style: TextStyle(color: targetRank == 1 ? Colors.amber : Colors.redAccent, fontSize: 10)),
                                if (isLeaderTarget)
                                  const Text("🎯 FINAL TARGET", style: TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            trailing: (amIAlive && targetIsAlive)
                                ? _buildActionButtons(
                                    context: context, 
                                    phase: phase, 
                                    myRole: myRole, 
                                    targetId: targetId, 
                                    isMe: isMe, 
                                    roles: roles, 
                                    lp: lp, 
                                    isSelected: isMyTarget,
                                    detectiveHasActed: detectiveHasActed,
                                    roomId: roomId,
                                  )
                                : null,
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMafiaStatusBanner(LanguageProvider lp, int? rank, bool isLeader) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      color: isLeader ? Colors.amber.withOpacity(0.2) : Colors.redAccent.withOpacity(0.1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(isLeader ? Icons.workspace_premium : Icons.security, color: isLeader ? Colors.amber : Colors.redAccent, size: 18),
          const SizedBox(width: 8),
          Text(
            isLeader ? "YOU ARE THE LEADER (Rank #1)" : "YOUR RANK: #$rank",
            style: TextStyle(color: isLeader ? Colors.amber : Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // --- HELPER WIDGETS (UNCHANGED BUT INCLUDED FOR COMPLETENESS) ---

  Widget _buildSkipButton(BuildContext context, String roomId, dynamic myCurrentVote, Map<String, dynamic> allVotes, LanguageProvider lp) {
    int skipCount = allVotes.values.where((v) => v == 'skip').length;
    bool isSkipped = myCurrentVote == 'skip';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isSkipped ? Colors.orange : Colors.blueGrey[700],
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () => RoomService().submitAction(roomId: roomId, actionType: 'vote', targetId: 'skip'),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSkipped ? Icons.fast_forward : Icons.redo, color: Colors.white),
            const SizedBox(width: 8),
            Text("${lp.translate('skip_vote')} ($skipCount)", 
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildVoteCount(String targetId, Map<String, dynamic> allVotes, LanguageProvider lp) {
    int count = allVotes.values.where((v) => v == targetId).length;
    if (count == 0) return const SizedBox.shrink();
    return Text("${lp.translate('votes')}: $count", 
      style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12));
  }

  Widget? _buildActionButtons({
    required BuildContext context, 
    required String phase, 
    required String myRole, 
    required String targetId, 
    required bool isMe, 
    required Map roles, 
    required LanguageProvider lp, 
    required bool isSelected,
    required bool detectiveHasActed,
    required String roomId,
  }) {
    ButtonStyle buttonStyle(Color color) => TextButton.styleFrom(
      backgroundColor: isSelected ? color : color.withOpacity(0.1),
      foregroundColor: isSelected ? Colors.white : color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );

    if (phase == "Day" && !isMe) {
      return TextButton(
        style: buttonStyle(Colors.orange),
        onPressed: () => RoomService().submitAction(roomId: roomId, actionType: 'vote', targetId: targetId),
        child: Text(lp.translate(isSelected ? 'voted' : 'vote').toUpperCase(), 
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      );
    }

    if (phase == "Night") {
      if (myRole == "Mafia" && !isMe) {
        return TextButton(
          style: buttonStyle(Colors.red),
          onPressed: () => RoomService().submitAction(roomId: roomId, actionType: 'kill', targetId: targetId),
          child: Text(lp.translate(isSelected ? 'targeted' : 'kill').toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        );
      }
      
      if (myRole == "Doctor") {
        return TextButton(
          style: buttonStyle(Colors.green),
          onPressed: () => RoomService().submitAction(roomId: roomId, actionType: 'save', targetId: targetId),
          child: Text(lp.translate(isSelected ? 'saved' : 'save').toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        );
      }
      
      if (myRole == "Detective" && !isMe) {
        return TextButton(
          style: buttonStyle(Colors.blue),
          onPressed: detectiveHasActed ? null : () {
            _investigatePlayer(context, targetId, roles, lp);
            RoomService().submitAction(roomId: roomId, actionType: 'check', targetId: targetId);
          },
          child: Text(lp.translate(detectiveHasActed ? 'checked' : 'check').toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        );
      }
    }
    return null;
  }

  void _investigatePlayer(BuildContext context, String targetId, Map roles, LanguageProvider lp) {
    String result = roles[targetId] == "Mafia" ? lp.translate('is_mafia') : lp.translate('is_citizen');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator(color: Colors.blue)),
    );

    Future.delayed(const Duration(seconds: 1), () {
      Navigator.pop(context); 
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(lp.translate('detective_report')),
          content: Text("${lp.translate('investigation_result')} $result"),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(lp.translate('close')))],
        ),
      );
    });
  }

  Widget _buildEventBanner(String eventKey, String phase, LanguageProvider lp) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: phase == "Night" ? Colors.redAccent.withOpacity(0.1) : Colors.orangeAccent.withOpacity(0.15),
        border: Border(left: BorderSide(width: 4, color: phase == "Night" ? Colors.red : Colors.orange)),
      ),
      child: Text("📢 ${lp.translate(eventKey)}",
        style: TextStyle(fontWeight: FontWeight.bold, color: phase == "Night" ? Colors.redAccent : Colors.orange[900])),
    );
  }

  Widget _buildRoleCard(String myRole, String phase, bool amIAlive, LanguageProvider lp) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: !amIAlive ? Colors.red[900] : (phase == "Night" ? Colors.grey[850] : Colors.white),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Text(!amIAlive ? lp.translate('you_are_dead').toUpperCase() : lp.translate('secret_role').toUpperCase(),
            style: TextStyle(fontSize: 12, letterSpacing: 1.2, color: amIAlive ? Colors.grey : Colors.white70)),
          const SizedBox(height: 8),
          Text(lp.translate(myRole.toLowerCase()), style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold,
            color: myRole == "Mafia" ? Colors.red : (amIAlive ? Colors.blue : Colors.white))),
        ],
      ),
    );
  }

  Widget _buildInstructionText(String phase, String myRole, bool amIAlive, LanguageProvider lp) {
    if (!amIAlive) return Padding(padding: const EdgeInsets.all(16), child: Text(lp.translate('ghost_msg'), textAlign: TextAlign.center));
    String key = (phase == "Day") ? "day_instruction" : "${myRole.toLowerCase()}_desc";
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Text(lp.translate(key), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colors.blueGrey)),
    );
  }

  Widget _buildWinnerScreen(BuildContext context, String? winner, bool isOwner, LanguageProvider lp, String roomId) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emoji_events, size: 120, color: Colors.amber),
            const SizedBox(height: 24),
            Text(winner != null ? lp.translate(winner) : lp.translate('game_over'),
              style: const TextStyle(fontSize: 36, color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 48),
            if (isOwner)
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15)),
                onPressed: () => RoomService().stopGame(roomId),
                child: Text(lp.translate('back_to_lobby'), style: const TextStyle(fontSize: 18, color: Colors.white)),
              )
            else
              Text(lp.translate('waiting_reset'), style: const TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}