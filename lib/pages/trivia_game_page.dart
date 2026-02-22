import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../../services/trivia_service.dart';
import '../../providers/language_provider.dart';

class TriviaGamePage extends StatefulWidget {
  final String roomId;
  final String myId;

  const TriviaGamePage({super.key, required this.roomId, required this.myId});

  @override
  State<TriviaGamePage> createState() => _TriviaGamePageState();
}

class _TriviaGamePageState extends State<TriviaGamePage> {
  final TriviaService _service = TriviaService();
  int _secondsRemaining = 10;
  Timer? _timer;
  Timestamp? _lastStartTime;
  
  final TextEditingController _timeController = TextEditingController(text: "10");

  @override
  void dispose() {
    _timer?.cancel();
    _timeController.dispose();
    super.dispose();
  }

  // --- TIMER SYNC LOGIC ---
  void _syncTimer(Timestamp? serverStartTime, int timeLimit, bool isOwner, Map<String, dynamic> gameData) {
    if (serverStartTime == null) return;

    if (_lastStartTime != serverStartTime) {
      _lastStartTime = serverStartTime;
      _timer?.cancel();

      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        
        final now = DateTime.now();
        final start = serverStartTime.toDate();
        final elapsed = now.difference(start).inSeconds;
        final remaining = timeLimit - elapsed;

        if (remaining <= 0) {
          timer.cancel();
          setState(() => _secondsRemaining = 0);
          
          if (isOwner && gameData['winner'] == null) {
            _service.evaluateStage(widget.roomId, gameData);
          }
        } else {
          setState(() => _secondsRemaining = remaining);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    
    // Get Language Code from Provider
    String lang = lp.currentLocale.languageCode; 
    if (lang != 'en' && lang != 'ku') lang = 'en';

    return Scaffold(
      backgroundColor: const Color(0xFF2D0B52), // Deep Purple Theme
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.white),
        title: Text(lp.translate('trivia'), style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          var roomData = snapshot.data!.data() as Map<String, dynamic>;
          var g = roomData['gameData'] ?? {};
          bool isOwner = roomData['createdBy'] == widget.myId;

          // --- 1. SETUP PHASE ---
          if (g['questions'] == null) {
            return _buildSetupScreen(isOwner, roomData['members'], lp);
          }

          // --- 2. WINNER SCREEN ---
          if (roomData['gameState'] == 'finished') {
            return _buildWinnerScreen(g['winner'], lp);
          }

          // --- 3. GAME PLAY ---
          List alivePlayers = g['alivePlayers'] ?? [];
          bool amIAlive = alivePlayers.contains(widget.myId);
          int stage = g['stage'] ?? 0;
          List questions = g['questions'];
          
          if (stage >= questions.length) return Center(child: Text(lp.translate('game_over'), style: const TextStyle(color: Colors.white)));

          var currentQData = questions[stage];
          
          // --- GET TRANSLATED QUESTION ---
          Map<String, dynamic> qMap = Map<String, dynamic>.from(currentQData['q']);
          String questionText = qMap[lang] ?? qMap['en'] ?? lp.translate('error_loading_question');

          Map<String, dynamic> optsMap = Map<String, dynamic>.from(currentQData['opts']);
          List<dynamic> optionsList = optsMap[lang] ?? optsMap['en'] ?? [];

          _syncTimer(g['startTime'], g['timeLimit'], isOwner, g);

          return Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    // Top Info
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildInfoBadge(Icons.layers, "${lp.translate('stage')} ${stage + 1}"),
                        _buildInfoBadge(Icons.people, "${alivePlayers.length} ${lp.translate('alive')}"),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // Timer
                    Container(
                      width: 80, height: 80,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _secondsRemaining <= 3 ? Colors.red : Colors.pinkAccent, 
                          width: 4
                        ),
                      ),
                      child: Text(
                        "$_secondsRemaining", 
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Question Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A148C),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10)],
                      ),
                      child: Text(
                        questionText, 
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Options
                    if (amIAlive)
                      Expanded(
                        child: ListView.builder(
                          itemCount: optionsList.length,
                          itemBuilder: (context, index) {
                            Map answers = g['answers'] ?? {};
                            bool isSelected = answers[widget.myId] == index;

                            return GestureDetector(
                              onTap: () {
                                if (_secondsRemaining > 0) {
                                  _service.submitAnswer(widget.roomId, index);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                                decoration: BoxDecoration(
                                  color: isSelected ? Colors.amber : const Color(0xFF38006B),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: isSelected ? Colors.white : Colors.white24),
                                ),
                                child: Text(
                                  optionsList[index].toString(),
                                  style: TextStyle(
                                    color: isSelected ? Colors.black : Colors.white, 
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),

              // --- ELIMINATED OVERLAY ---
              if (!amIAlive)
                Container(
                  color: Colors.black.withOpacity(0.85),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.dangerous, color: Colors.red, size: 80),
                      const SizedBox(height: 10),
                      Text(lp.translate('eliminated'), style: const TextStyle(color: Colors.red, fontSize: 32, fontWeight: FontWeight.w900)),
                      Text(lp.translate('spectator_mode'), style: const TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSetupScreen(bool isOwner, List members, LanguageProvider lp) {
    if (!isOwner) {
      return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const CircularProgressIndicator(color: Colors.amber),
        const SizedBox(height: 20),
        Text(lp.translate('waiting_host'), style: const TextStyle(color: Colors.white))
      ]));
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text("🧠", style: TextStyle(fontSize: 60)),
            const SizedBox(height: 20),
            Text(lp.translate('setup_game'), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),
            
            TextField(
              controller: _timeController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: lp.translate('time_per_question'),
                labelStyle: const TextStyle(color: Colors.white54),
                enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.amber)),
              ),
            ),
            const SizedBox(height: 30),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.all(16)),
                onPressed: () {
                  int time = int.tryParse(_timeController.text) ?? 10;
                  _service.startTrivia(widget.roomId, members, time);
                },
                child: Text(lp.translate('start_game'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildWinnerScreen(String? winnerId, LanguageProvider lp) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text("🏆", style: TextStyle(fontSize: 80)),
          const SizedBox(height: 20),
          Text(lp.translate('winner'), style: const TextStyle(color: Colors.amber, fontSize: 32, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (winnerId == 'no_one')
            Text(lp.translate('everyone_eliminated'), style: const TextStyle(color: Colors.white, fontSize: 20))
          else
            FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(winnerId).get(),
              builder: (context, snap) {
                if (!snap.hasData) return const CircularProgressIndicator();
                return Text(snap.data!['username'], style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold));
              },
            ),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.purple),
            child: Text(lp.translate('back_to_lobby')),
          )
        ],
      ),
    );
  }

  Widget _buildInfoBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 16),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}