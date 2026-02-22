import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/language_provider.dart';

class IslamicTriviaPage extends StatefulWidget {
  final String language;
  const IslamicTriviaPage({super.key, required this.language});

  @override
  State<IslamicTriviaPage> createState() => _IslamicTriviaPageState();
}

class _IslamicTriviaPageState extends State<IslamicTriviaPage> {
  // --- STATE VARIABLES ---
  List<dynamic> _allQuestions = [];
  List<dynamic> _quizQuestions = []; // The selected subset
  bool _isLoading = true;
  bool _isSetupMode = true; // True = Show Setup Screen, False = Show Quiz

  // Setup Options
  int _questionCount = 5;
  int _timePerQuestion = 15; // Seconds

  // Quiz State
  int _currentIndex = 0;
  int _score = 0;
  bool _isAnswered = false;
  int? _selectedOptionIndex;
  int? _correctOptionIndex;
  
  // Timer
  Timer? _timer;
  int _timeLeft = 15;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // --- 1. LOAD DATA ---
  Future<void> _loadQuestions() async {
    try {
      final String response = await rootBundle.loadString('assets/data/islamic_questions.json');
      final List<dynamic> data = json.decode(response);
      setState(() {
        _allQuestions = data;
        _isLoading = false;
      });
    } catch (e) {
      print("Error loading JSON: $e");
      setState(() => _isLoading = false);
    }
  }

  // --- 2. START QUIZ ---
  void _startQuiz() {
    // Shuffle and pick the requested number of questions
    List<dynamic> shuffled = List.from(_allQuestions)..shuffle();
    if (shuffled.length > _questionCount) {
      _quizQuestions = shuffled.sublist(0, _questionCount);
    } else {
      _quizQuestions = shuffled;
    }

    setState(() {
      _isSetupMode = false;
      _currentIndex = 0;
      _score = 0;
      _isAnswered = false;
      _timeLeft = _timePerQuestion;
    });
    
    _startTimer();
  }

  // --- 3. TIMER LOGIC ---
  void _startTimer() {
    _timer?.cancel();
    setState(() => _timeLeft = _timePerQuestion);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0) {
        setState(() => _timeLeft--);
      } else {
        // Time's up!
        _timer?.cancel();
        _handleTimeUp();
      }
    });
  }

  void _handleTimeUp() {
    if (_isAnswered) return;

    final currentQ = _quizQuestions[_currentIndex];
    final correctIndex = _parseCorrectIndex(currentQ['correct_answer']);

    setState(() {
      _isAnswered = true;
      _selectedOptionIndex = -1; // -1 means no selection (Time Up)
      _correctOptionIndex = correctIndex;
    });
  }

  // --- 4. GAMEPLAY LOGIC ---
  int _parseCorrectIndex(String letter) {
    switch (letter.toUpperCase()) {
      case 'A': return 0;
      case 'B': return 1;
      case 'C': return 2;
      case 'D': return 3;
      default: return 0;
    }
  }

  void _checkAnswer(int selectedIndex) {
    if (_isAnswered) return;
    _timer?.cancel(); // Stop timer when user answers

    final question = _quizQuestions[_currentIndex];
    final correctIndex = _parseCorrectIndex(question['correct_answer']);
    final points = question['points'] as int? ?? 10;

    setState(() {
      _isAnswered = true;
      _selectedOptionIndex = selectedIndex;
      _correctOptionIndex = correctIndex;

      if (selectedIndex == correctIndex) {
        _score += points;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _quizQuestions.length - 1) {
      setState(() {
        _currentIndex++;
        _isAnswered = false;
        _selectedOptionIndex = null;
        _correctOptionIndex = null;
        _timeLeft = _timePerQuestion;
      });
      _startTimer();
    } else {
      _showResultDialog();
    }
  }

  void _showResultDialog() {
    final lp = Provider.of<LanguageProvider>(context, listen: false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFE8F5E9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Icon(Icons.stars, color: Colors.amber, size: 60),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              lp.translate('winner'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00695C)),
            ),
            const SizedBox(height: 10),
            Text(
              "${lp.translate('score')}: $_score",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _isSetupMode = true; // Go back to setup screen
              });
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00695C), foregroundColor: Colors.white),
            child: Text(lp.translate('close')), // Or "New Game"
          ),
        ],
      ),
    );
  }

  String _getText(Map<String, dynamic> map) {
    return map[widget.language] ?? map['en'] ?? "";
  }

  // --- UI ---

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF004D40),
        body: Center(child: CircularProgressIndicator(color: Colors.amber)),
      );
    }

    // --- SETUP SCREEN ---
    if (_isSetupMode) {
      return Scaffold(
        backgroundColor: const Color(0xFF004D40),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(lp.translate('setup_game'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.settings_suggest, size: 80, color: Colors.amber),
              const SizedBox(height: 40),
              
              // Question Count Slider
              Text("${lp.translate('question')}: $_questionCount", style: const TextStyle(color: Colors.white, fontSize: 18)),
              Slider(
                value: _questionCount.toDouble(),
                min: 3,
                max: _allQuestions.length.toDouble(),
                divisions: _allQuestions.length - 3,
                activeColor: Colors.amber,
                label: "$_questionCount",
                onChanged: (val) => setState(() => _questionCount = val.toInt()),
              ),
              
              const SizedBox(height: 30),

              // Timer Slider
              Text("${lp.translate('time_per_question')}: $_timePerQuestion sec", style: const TextStyle(color: Colors.white, fontSize: 18)),
              Slider(
                value: _timePerQuestion.toDouble(),
                min: 5,
                max: 60,
                divisions: 11,
                activeColor: Colors.amber,
                label: "$_timePerQuestion s",
                onChanged: (val) => setState(() => _timePerQuestion = val.toInt()),
              ),

              const SizedBox(height: 50),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _startQuiz,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(lp.translate('start_game'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      );
    }

    // --- QUIZ SCREEN ---
    final currentQ = _quizQuestions[_currentIndex];
    final Map<String, dynamic> optionsMap = currentQ['options'];
    final List<dynamic> rawOptions = optionsMap[widget.language] ?? optionsMap['en'];
    final List<String> options = List<String>.from(rawOptions);

    return Scaffold(
      backgroundColor: const Color(0xFF004D40),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () {
            _timer?.cancel();
            setState(() => _isSetupMode = true); // Go back to setup instead of closing
          },
        ),
        title: Text(lp.translate('islamic_quiz'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(20)),
            child: Text("${lp.translate('score')}: $_score", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          )
        ],
      ),
      body: Column(
        children: [
          // Timer Bar
          LinearProgressIndicator(
            value: _timeLeft / _timePerQuestion,
            backgroundColor: Colors.white24,
            color: _timeLeft < 5 ? Colors.redAccent : Colors.lightGreenAccent,
            minHeight: 6,
          ),
          
          Expanded(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 20),
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F8E9),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${lp.translate('question')} ${_currentIndex + 1}/${_quizQuestions.length}", style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          const Icon(Icons.timer, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text("$_timeLeft s", style: TextStyle(color: _timeLeft < 5 ? Colors.red : Colors.grey.shade800, fontWeight: FontWeight.bold)),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 10),
                  
                  Text(_getText(currentQ['question']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF263238), height: 1.3)),
                  const SizedBox(height: 20),

                  Expanded(
                    child: ListView.builder(
                      itemCount: options.length,
                      itemBuilder: (context, index) {
                        return _buildOptionCard(index, options[index], lp);
                      },
                    ),
                  ),

                  if (_isAnswered)
                    Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: _selectedOptionIndex == _correctOptionIndex ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _selectedOptionIndex == _correctOptionIndex ? Colors.green : Colors.red),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(_selectedOptionIndex == _correctOptionIndex ? Icons.check_circle : Icons.cancel, color: _selectedOptionIndex == _correctOptionIndex ? Colors.green : Colors.red),
                              const SizedBox(width: 8),
                              Text(
                                _selectedOptionIndex == _correctOptionIndex ? lp.translate('correct_msg') : lp.translate('wrong_msg'),
                                style: TextStyle(fontWeight: FontWeight.bold, color: _selectedOptionIndex == _correctOptionIndex ? Colors.green.shade800 : Colors.red.shade800),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text("${lp.translate('explanation')}: ${_getText(currentQ['explanation'])}", style: TextStyle(color: Colors.grey.shade800, fontSize: 13)),
                        ],
                      ),
                    ),

                  if (_isAnswered)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _nextQuestion,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00695C),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(_currentIndex == _quizQuestions.length - 1 ? lp.translate('finish_btn') : lp.translate('next_btn'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionCard(int index, String text, LanguageProvider lp) {
    Color borderColor = Colors.grey.shade300;
    Color bgColor = Colors.white;
    IconData? icon;
    Color iconColor = Colors.grey;

    if (_isAnswered) {
      if (index == _correctOptionIndex) {
        borderColor = Colors.green;
        bgColor = Colors.green.shade100;
        icon = Icons.check_circle;
        iconColor = Colors.green;
      } else if (index == _selectedOptionIndex) {
        borderColor = Colors.red;
        bgColor = Colors.red.shade100;
        icon = Icons.cancel;
        iconColor = Colors.red;
      } else {
        bgColor = Colors.grey.shade100;
      }
    } else if (_selectedOptionIndex == index) {
      borderColor = const Color(0xFF00695C);
      bgColor = const Color(0xFFE0F2F1);
    }

    return GestureDetector(
      onTap: () => _checkAnswer(index),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 3))],
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: borderColor)),
              child: Center(child: Text(String.fromCharCode(65 + index), style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700))),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
            if (icon != null) Icon(icon, color: iconColor),
          ],
        ),
      ),
    );
  }
}