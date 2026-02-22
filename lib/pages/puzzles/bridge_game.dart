import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math';
import '../../providers/language_provider.dart';

class Person {
  final int id;
  final int speed;
  bool isLeft;
  bool isSelected;

  Person({
    required this.id,
    required this.speed,
    this.isLeft = true,
    this.isSelected = false,
  });
}

class BridgeGame extends StatefulWidget {
  final String language;
  const BridgeGame({super.key, required this.language});

  @override
  State<BridgeGame> createState() => _BridgeGameState();
}

class _BridgeGameState extends State<BridgeGame> {
  List<Person> people = [];
  int timeElapsed = 0;
  final int timeLimit = 17;
  bool isTorchLeft = true;
  bool isGameActive = true;
  String message = "";

  @override
  void initState() {
    super.initState();
    _initGame();
    
    // Show Instructions automatically on start
    WidgetsBinding.instance.addPostFrameCallback((_) => _showInstructions());
  }

  void _initGame() {
    setState(() {
      people = [
        Person(id: 1, speed: 1),
        Person(id: 2, speed: 2),
        Person(id: 3, speed: 5),
        Person(id: 4, speed: 10),
      ];
      timeElapsed = 0;
      isTorchLeft = true;
      isGameActive = true;
      message = "";
    });
  }

  // --- INSTRUCTIONS DIALOG ---
  void _showInstructions() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: Colors.amber),
            const SizedBox(width: 10),
            Text(lp.translate('how_to_play'), style: const TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRule(Icons.timer, lp.translate('bridge_obj'), Colors.redAccent),
            const SizedBox(height: 15),
            _buildRule(Icons.groups, lp.translate('bridge_rule_1'), Colors.white70),
            const SizedBox(height: 10),
            _buildRule(Icons.speed, lp.translate('bridge_rule_2'), Colors.orangeAccent),
            const SizedBox(height: 10),
            _buildRule(Icons.highlight, lp.translate('bridge_rule_3'), Colors.yellowAccent),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
            child: Text(lp.translate('start_btn')),
          )
        ],
      ),
    );
  }

  Widget _buildRule(IconData icon, String text, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4))),
      ],
    );
  }

  // --- LOGIC ---

  void _toggleSelection(Person person) {
    if (!isGameActive) return;
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    setState(() {
      if (person.isLeft != isTorchLeft) {
        _showMessage(lp.translate('torch_error'));
        return;
      }

      if (person.isSelected) {
        person.isSelected = false;
      } else {
        int selected = people.where((p) => p.isSelected).length;
        if (selected >= 2) {
          _showMessage(lp.translate('max_people_error'));
          return;
        }
        person.isSelected = true;
        _showMessage(""); // Clear errors
      }
    });
  }

  void _movePeople() {
    if (!isGameActive) return;
    final lp = Provider.of<LanguageProvider>(context, listen: false);

    List<Person> selectedPeople = people.where((p) => p.isSelected).toList();

    if (selectedPeople.isEmpty) {
      _showMessage(lp.translate('select_error'));
      return;
    }

    setState(() {
      int moveCost = selectedPeople.map((p) => p.speed).reduce(max);
      timeElapsed += moveCost;

      for (var p in selectedPeople) {
        p.isLeft = !p.isLeft;
        p.isSelected = false;
      }
      isTorchLeft = !isTorchLeft;

      _checkGameStatus(lp);
    });
  }

  void _checkGameStatus(LanguageProvider lp) {
    if (timeElapsed > timeLimit) {
      isGameActive = false;
      _showResultDialog(false, lp);
      return;
    }

    bool allRight = people.every((p) => !p.isLeft);
    if (allRight) {
      isGameActive = false;
      _showResultDialog(true, lp);
    }
  }

  void _showMessage(String msg) {
    setState(() => message = msg);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => message = "");
    });
  }

  void _showResultDialog(bool won, LanguageProvider lp) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141E30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Icon(
          won ? Icons.emoji_events : Icons.sentiment_very_dissatisfied,
          color: won ? Colors.amber : Colors.red,
          size: 60,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              won ? lp.translate('success') : lp.translate('torch_died'),
              style: TextStyle(
                color: won ? Colors.greenAccent : Colors.redAccent,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              won
                  ? "${lp.translate('success_msg')} $timeElapsed min."
                  : "${lp.translate('fail_msg')} ($timeElapsed/$timeLimit min).",
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(lp.translate('exit'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _initGame();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
            child: Text(lp.translate('play_again')),
          ),
        ],
      ),
    );
  }

  Color _getPersonColor(int speed) {
    switch (speed) {
      case 1: return Colors.blue;
      case 2: return Colors.green;
      case 5: return Colors.orange;
      case 10: return Colors.red;
      default: return Colors.grey;
    }
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final leftSidePeople = people.where((p) => p.isLeft).toList();
    final rightSidePeople = people.where((p) => !p.isLeft).toList();

    final size = MediaQuery.of(context).size;
    final w = size.width;
    final h = size.height;

    final stageHeight = (h * 0.38).clamp(240.0, 360.0);
    final bankWidth = (w * 0.20).clamp(70.0, 120.0);
    final torchSize = (w * 0.10).clamp(30.0, 50.0);
    final personSize = (w * 0.14).clamp(48.0, 70.0);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          lp.translate('bridge_title'),
          style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Colors.white),
            onPressed: _showInstructions,
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020111), Color(0xFF191621)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. HUD
              Padding(
                padding: EdgeInsets.all(w * 0.05),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    vertical: h * 0.015,
                    horizontal: w * 0.06,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        const Icon(Icons.timer, color: Colors.amber),
                        const SizedBox(width: 8),
                        Text(
                          "$timeElapsed min",
                          style: TextStyle(
                            fontSize: (w * 0.05).clamp(16.0, 22.0),
                            fontWeight: FontWeight.bold,
                            color: timeElapsed > 12 ? Colors.red : Colors.white,
                          ),
                        ),
                      ]),
                      Row(children: [
                        const Icon(Icons.warning, color: Colors.redAccent),
                        const SizedBox(width: 8),
                        Text(
                          "${lp.translate('limit_lbl')}: $timeLimit",
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: (w * 0.045).clamp(14.0, 20.0),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),

              // 2. ERROR MESSAGE
              SizedBox(
                height: h * 0.04,
                child: Text(
                  message,
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: (w * 0.04).clamp(14.0, 18.0),
                  ),
                ),
              ),

              const Spacer(),

              // 3. GAME STAGE
              LayoutBuilder(builder: (context, constraints) {
                final stageW = constraints.maxWidth;
                final torchLeftX = bankWidth + 15;
                final torchRightX = stageW - bankWidth - torchSize - 15;

                return Container(
                  height: stageHeight,
                  margin: EdgeInsets.symmetric(horizontal: w * 0.03),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F2027), Color(0xFF2C5364)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    border: Border.all(color: const Color(0xFF2C3E50), width: 4),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Bridge
                      Positioned(
                        top: stageHeight * 0.42,
                        left: bankWidth,
                        right: bankWidth,
                        height: stageHeight * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF5D4037),
                            borderRadius: BorderRadius.circular(5),
                            boxShadow: const [
                              BoxShadow(color: Colors.black54, offset: Offset(0, 5), blurRadius: 5)
                            ],
                          ),
                        ),
                      ),

                      // Left Bank
                      Positioned(
                        left: 0, top: 0, bottom: 0, width: bankWidth,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFF3E2723),
                            borderRadius: BorderRadius.horizontal(left: Radius.circular(16)),
                            border: Border(right: BorderSide(color: Color(0xFF2E7D32), width: 4)),
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              children: leftSidePeople.map((p) => _buildPerson(p, personSize)).toList(),
                            ),
                          ),
                        ),
                      ),

                      // Right Bank
                      Positioned(
                        right: 0, top: 0, bottom: 0, width: bankWidth,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFF3E2723),
                            borderRadius: BorderRadius.horizontal(right: Radius.circular(16)),
                            border: Border(left: BorderSide(color: Color(0xFF2E7D32), width: 4)),
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              children: rightSidePeople.map((p) => _buildPerson(p, personSize)).toList(),
                            ),
                          ),
                        ),
                      ),

                      // Torch
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeInOut,
                        left: isTorchLeft ? torchLeftX : torchRightX,
                        top: stageHeight * 0.25,
                        child: Column(
                          children: [
                            Icon(
                              Icons.local_fire_department,
                              color: Colors.orange,
                              size: torchSize,
                              shadows: [Shadow(color: Colors.orange.shade900, blurRadius: 20)],
                            ),
                            Container(
                              width: torchSize * 1.5,
                              height: 10,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(100),
                                boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.5), blurRadius: 20, spreadRadius: 10)],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const Spacer(),

              // 4. CONTROLS
              Padding(
                padding: EdgeInsets.only(
                  bottom: h * 0.04,
                  left: w * 0.04,
                  right: w * 0.04,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: w * 0.05,
                  runSpacing: 12,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _initGame,
                      icon: const Icon(Icons.refresh),
                      label: Text(lp.translate('reset')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF34495E),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(horizontal: w * 0.06, vertical: h * 0.018),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _movePeople,
                      icon: const Icon(Icons.directions_walk),
                      label: Text(lp.translate('cross_btn')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: Colors.black,
                        padding: EdgeInsets.symmetric(horizontal: w * 0.10, vertical: h * 0.018),
                        textStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: (w * 0.05).clamp(16.0, 20.0)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPerson(Person p, double size) {
    return GestureDetector(
      onTap: () => _toggleSelection(p),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.symmetric(vertical: size * 0.12),
        width: p.isSelected ? size + 8 : size,
        height: p.isSelected ? size + 8 : size,
        decoration: BoxDecoration(
          color: const Color(0xFFBDC3C7),
          shape: BoxShape.circle,
          border: Border.all(
            color: p.isSelected ? Colors.amber : _getPersonColor(p.speed),
            width: p.isSelected ? 4 : 3,
          ),
          boxShadow: p.isSelected
              ? [const BoxShadow(color: Colors.amber, blurRadius: 15)]
              : [const BoxShadow(color: Colors.black45, blurRadius: 5)],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "${p.speed}",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: (size * 0.35).clamp(14.0, 20.0),
                  color: const Color(0xFF2C3E50),
                ),
              ),
              Text(
                "min",
                style: TextStyle(
                  fontSize: (size * 0.15).clamp(8.0, 10.0),
                  color: const Color(0xFF2C3E50),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}