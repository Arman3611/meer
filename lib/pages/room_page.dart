import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'dart:ui';

// Pages & Services
import 'MafiaGamePage.dart';
import 'SpyfallGamePage.dart'; 
import 'UnoGamePage.dart'; 
import 'SkyjoGamePage.dart'; 
import 'QuoridorGamePage.dart'; 
import 'Trivia_Game_Page.dart'; 
import '../services/room_service.dart';
import '../services/mafia_service.dart'; 
import '../services/spyfall_service.dart'; 
import '../services/uno_service.dart';
import '../services/skyjo_service.dart'; 
import '../services/quoridor_service.dart'; 
import '../providers/language_provider.dart';

class RoomDetailsPage extends StatefulWidget {
  final String roomId;
  final String roomName;

  const RoomDetailsPage({super.key, required this.roomId, required this.roomName});

  @override
  State<RoomDetailsPage> createState() => _RoomDetailsPageState();
}

class _RoomDetailsPageState extends State<RoomDetailsPage> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _slideController;
  
  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  // Responsive breakpoints
  bool _isMobile(BuildContext context) => MediaQuery.of(context).size.width < 600;
  bool _isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= 600 && width < 1024;
  }
  bool _isDesktop(BuildContext context) => MediaQuery.of(context).size.width >= 1024;

  // Responsive padding
  EdgeInsets _getHorizontalPadding(BuildContext context) {
    if (_isDesktop(context)) return const EdgeInsets.symmetric(horizontal: 80);
    if (_isTablet(context)) return const EdgeInsets.symmetric(horizontal: 40);
    return const EdgeInsets.symmetric(horizontal: 20);
  }

  // Responsive max width for content
  double _getMaxContentWidth(BuildContext context) {
    if (_isDesktop(context)) return 1200;
    return double.infinity;
  }

  @override
  Widget build(BuildContext context) {
    final String myId = FirebaseAuth.instance.currentUser!.uid;
    final lp = context.watch<LanguageProvider>();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
      builder: (context, roomSnapshot) {
        if (!roomSnapshot.hasData) {
          return Scaffold(
            backgroundColor: const Color(0xFF0A0E27),
            body: Center(
              child: _buildLoadingIndicator(),
            ),
          );
        }
        
        if (!roomSnapshot.data!.exists) {
          return Scaffold(
            backgroundColor: const Color(0xFF0A0E27),
            body: Center(
              child: _buildErrorCard(lp.translate('room_not_found')),
            ),
          );
        }

        var roomData = roomSnapshot.data!.data() as Map<String, dynamic>;
        bool isOwner = roomData['createdBy'] == myId;
        List<dynamic> currentMembers = roomData['members'] ?? [];

        if (!currentMembers.contains(myId)) {
          return Scaffold(
            backgroundColor: const Color(0xFF0A0E27),
            body: Center(
              child: _buildErrorCard(lp.translate('you_kicked')),
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF0A0E27),
          extendBodyBehindAppBar: true,
          body: Stack(
            children: [
              // Animated background
              _buildAnimatedBackground(),
              
              // Main content with responsive layout
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: _getMaxContentWidth(context),
                  ),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      _buildGlassAppBar(context, isOwner, lp),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: _isMobile(context) ? 20 : 40,
                            bottom: 40,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildGameCenterSection(context, isOwner, widget.roomId, roomData, lp, myId),
                              SizedBox(height: _isMobile(context) ? 32 : 48),
                              _buildMembersSection(context, currentMembers, isOwner, myId, lp),
                              SizedBox(height: _isMobile(context) ? 32 : 48),
                              if (isOwner)
                                _buildInviteSection(myId, widget.roomId, currentMembers, lp)
                              else
                                _buildLockedSection(lp),
                              const SizedBox(height: 40),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============ ANIMATED BACKGROUND ============
  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        // Base gradient
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0A0E27),
                Color(0xFF1A1F3A),
                Color(0xFF0F1629),
              ],
            ),
          ),
        ),
        // Animated orbs
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            return Stack(
              children: [
                Positioned(
                  top: -100 + (_pulseController.value * 50),
                  right: -50,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.purple.withOpacity(0.15),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -150 + (_pulseController.value * 30),
                  left: -100,
                  child: Container(
                    width: 400,
                    height: 400,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.blue.withOpacity(0.1),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ============ GLASS MORPHISM APP BAR ============
  Widget _buildGlassAppBar(BuildContext context, bool isOwner, LanguageProvider lp) {
    final isMobile = _isMobile(context);
    
    return SliverAppBar(
      expandedHeight: isMobile ? 160 : 200,
      pinned: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                  size: isMobile ? 18 : 22,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: isOwner 
                    ? Colors.red.withOpacity(0.2)
                    : Colors.orange.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isOwner 
                      ? Colors.red.withOpacity(0.3)
                      : Colors.orange.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    isOwner ? Icons.delete_outline_rounded : Icons.logout_rounded,
                    color: isOwner ? Colors.red.shade300 : Colors.orange.shade300,
                    size: isMobile ? 20 : 24,
                  ),
                  onPressed: () => isOwner 
                    ? _deleteRoom(context, lp) 
                    : _leaveRoom(context, lp),
                ),
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        titlePadding: EdgeInsets.only(
          bottom: isMobile ? 16 : 24,
          left: isMobile ? 16 : 24,
          right: isMobile ? 16 : 24,
        ),
        title: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 20 : 32,
                vertical: isMobile ? 10 : 14,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Text(
                widget.roomName,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: isMobile ? 18 : 24,
                  letterSpacing: 0.5,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.purple.withOpacity(0.3),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============ GAME CENTER SECTION ============
  Widget _buildGameCenterSection(
    BuildContext context,
    bool isOwner,
    String roomId,
    Map<String, dynamic> roomData,
    LanguageProvider lp,
    String myId,
  ) {
    String? activeGame = roomData['activeGame'];
    String? gameState = roomData['gameState'];

    return Padding(
      padding: _getHorizontalPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            lp.translate('game_center'),
            Icons.sports_esports_rounded,
            const Color(0xFFFF6B6B),
          ),
          SizedBox(height: _isMobile(context) ? 20 : 28),
          if (activeGame == null)
            isOwner
                ? _buildGameSelectionGrid(context, roomId, lp)
                : _buildWaitingCard(context, lp)
          else
            _buildActiveGameCard(
              context,
              isOwner,
              roomId,
              roomData,
              activeGame,
              gameState,
              lp,
              myId,
            ),
        ],
      ),
    );
  }

Widget _buildGameSelectionGrid(BuildContext context, String roomId, LanguageProvider lp) {
    final games = [
      {'id': 'Mafia', 'icon': Icons.security_rounded, 'gradient': [const Color(0xFF667eea), const Color(0xFF764ba2)]},
      {'id': 'Spyfall', 'icon': Icons.radar_rounded, 'gradient': [const Color(0xFFf093fb), const Color(0xFFF5576c)]},
      {'id': 'Uno', 'icon': Icons.style_rounded, 'gradient': [const Color(0xFFfa709a), const Color(0xFFfee140)]},
      {'id': 'Skyjo', 'icon': Icons.grid_on_rounded, 'gradient': [const Color(0xFF4facfe), const Color(0xFF00f2fe)]},
      {'id': 'Quoridor', 'icon': Icons.grid_goldenratio, 'gradient': [const Color(0xFF43e97b), const Color(0xFF38f9d7)]},
      {'id': 'Trivia', 'icon': Icons.quiz_rounded, 'gradient': [const Color(0xFFffecd2), const Color(0xFFfcb69f)]},
    ];

    final isMobile = _isMobile(context);

    if (isMobile) {
      return SizedBox(
        // Increased height to prevent shadow clipping
        height: 165, 
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: games.length,
          // contentPadding allows the shadow of the last/first card to show fully
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12), 
          itemBuilder: (context, i) {
            final game = games[i];
            return Padding(
              // Spacing between cards
              padding: const EdgeInsets.only(right: 16), 
              child: _buildGameCard(
                context,
                roomId,
                game['id'] as String,
                game['icon'] as IconData,
                game['gradient'] as List<Color>,
                lp,
              ),
            );
          },
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 12),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _isDesktop(context) ? 6 : 3,
        crossAxisSpacing: 20,
        mainAxisSpacing: 20,
        childAspectRatio: 0.85,
      ),
      itemCount: games.length,
      itemBuilder: (context, i) {
        final game = games[i];
        return _buildGameCard(
          context,
          roomId,
          game['id'] as String,
          game['icon'] as IconData,
          game['gradient'] as List<Color>,
          lp,
        );
      },
    );
  }

  Widget _buildGameCard(
    BuildContext context,
    String roomId,
    String gameId,
    IconData icon,
    List<Color> gradientColors,
    LanguageProvider lp,
  ) {
    final isMobile = _isMobile(context);
    final double cardWidth = isMobile ? 125.0 : double.infinity;

    return GestureDetector(
      onTap: () => RoomService().selectGame(roomId, gameId),
      child: Container(
        width: cardWidth,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(28), // Smoother rounded corners
        
        ),
        child: Padding(
          // Internal padding to keep the content away from the glass edges
          padding: const EdgeInsets.all(3.0), 
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.15),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Icon Container with inner glow effect
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        shape: BoxShape.circle,
                        boxShadow: [
                           BoxShadow(
                             color: Colors.black.withOpacity(0.1),
                             blurRadius: 8,
                             spreadRadius: 1,
                           )
                        ]
                      ),
                      child: Icon(icon, color: Colors.white, size: isMobile ? 26 : 32),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        lp.translate(gameId.toLowerCase()),
                        style: TextStyle(
                          fontSize: isMobile ? 12 : 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  Widget _buildActiveGameCard(
    BuildContext context,
    bool isOwner,
    String roomId,
    Map<String, dynamic> roomData,
    String activeGame,
    String? gameState,
    LanguageProvider lp,
    String myId,
  ) {
    bool isLobby = gameState == 'lobby';
    final isMobile = _isMobile(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF667eea),
            Color(0xFF764ba2),
            Color(0xFFf093fb),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF667eea).withOpacity(0.5),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 2,
              ),
            ),
            padding: EdgeInsets.all(isMobile ? 20 : 32),
            child: Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: EdgeInsets.all(isMobile ? 10 : 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Icons.sports_esports_rounded,
                            color: Colors.white,
                            size: isMobile ? 24 : 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lp.translate(activeGame.toLowerCase()),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isMobile ? 20 : 24,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isLobby
                                    ? Colors.amber.withOpacity(0.3)
                                    : Colors.green.withOpacity(0.3),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isLobby
                                      ? Colors.amber.withOpacity(0.5)
                                      : Colors.green.withOpacity(0.5),
                                ),
                              ),
                              child: Text(
                                isLobby
                                    ? lp.translate('lobby').toUpperCase()
                                    : lp.translate('playing').toUpperCase(),
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isMobile ? 10 : 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isOwner && isLobby && activeGame == "Mafia")
                          _buildGlassIconButton(
                            Icons.tune_rounded,
                            Colors.white,
                            () => _showMafiaSettings(
                              context,
                              roomId,
                              roomData['mafiaSettings'] ?? {},
                              lp,
                            ),
                          ),
                        if (isOwner && isLobby && activeGame == "Mafia")
                          const SizedBox(width: 8),
                        if (isOwner)
                          _buildGlassIconButton(
                            Icons.close_rounded,
                            Colors.red.shade300,
                            () => RoomService().stopGame(roomId),
                          ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: isMobile ? 20 : 28),
                _buildGradientButton(
                  text: isLobby
                      ? (isOwner
                          ? lp.translate('start_game')
                          : lp.translate('waiting_start'))
                      : lp.translate('enter_game'),
                  icon: isLobby ? Icons.play_arrow_rounded : Icons.sports_esports_rounded,
                  onPressed: () => _handleGameAction(
                    context,
                    isOwner,
                    activeGame,
                    gameState,
                    roomId,
                    roomData,
                    myId,
                  ),
                  enabled: !isLobby || isOwner,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWaitingCard(BuildContext context, LanguageProvider lp) {
    final isMobile = _isMobile(context);
    
    return Container(
      padding: EdgeInsets.all(isMobile ? 24 : 32),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withOpacity(0.1),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              return Transform.scale(
                scale: 1.0 + (_pulseController.value * 0.1),
                child: Container(
                  padding: EdgeInsets.all(isMobile ? 16 : 20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blue.withOpacity(0.2),
                  ),
                  child: Icon(
                    Icons.hourglass_empty_rounded,
                    size: isMobile ? 32 : 40,
                    color: Colors.blue,
                  ),
                ),
              );
            },
          ),
          SizedBox(height: isMobile ? 16 : 20),
          Text(
            lp.translate('waiting_owner_game'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: isMobile ? 14 : 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============ MEMBERS SECTION ============
 Widget _buildMembersSection(
    BuildContext context,
    List<dynamic> memberIds,
    bool isOwner,
    String myId,
    LanguageProvider lp,
  ) {
    final isMobile = _isMobile(context);
    final isDesktop = _isDesktop(context);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: _getHorizontalPadding(context),
          child: _buildSectionHeader(
            lp.translate('room_members'),
            Icons.group_rounded,
            const Color(0xFF4ECDC4),
          ),
        ),
        // INCREASED HEIGHT: From 150 to 170 to give space for the delete button at the top
        const SizedBox(height: 20),
        
        if (isDesktop || _isTablet(context))
          Padding(
            padding: _getHorizontalPadding(context),
            child: Wrap(
              spacing: 20,
              runSpacing: 25,
              children: memberIds.map((memberId) {
                return _buildMemberFuture(memberId, myId, isOwner, lp);
              }).toList(),
            ),
          )
        else
          SizedBox(
            height: 160, // Fixed height for horizontal scroll
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              // PADDING: Extra top padding so the delete icon isn't clipped by the top of the list
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10), 
              physics: const BouncingScrollPhysics(),
              itemCount: memberIds.length,
              itemBuilder: (context, index) {
                return _buildMemberFuture(memberIds[index], myId, isOwner, lp);
              },
            ),
          ),
      ],
    );
  }

  // Helper to fetch member data
  Widget _buildMemberFuture(String memberId, String myId, bool isOwner, LanguageProvider lp) {
    bool isMe = memberId == myId;
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(memberId).get(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox(width: 100);
        String name = snap.data!['username'] ?? "User";
        String shortName = name.length > 8 ? "${name.substring(0, 8)}.." : name;

        return _buildMemberCard(context, memberId, name, shortName, isMe, isOwner, lp);
      },
    );
  }

  Widget _buildMemberCard(
    BuildContext context,
    String memberId,
    String name,
    String shortName,
    bool isMe,
    bool isOwner,
    LanguageProvider lp,
  ) {
    final isMobile = _isMobile(context);
    final size = isMobile ? 80.0 : 90.0;
    
    return Container(
      width: isMobile ? 100 : 110,
      margin: EdgeInsets.only(right: isMobile ? 12 : 0),
      child: Column(
        children: [
          Stack(
            // CRITICAL FIX: Allow the delete button to draw outside the box
            clipBehavior: Clip.none, 
            children: [
              // Avatar Circle
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isMe
                        ? [const Color(0xFF667eea), const Color(0xFF764ba2)]
                        : [Colors.white.withOpacity(0.1), Colors.white.withOpacity(0.05)],
                  ),
                  border: Border.all(
                    color: isMe ? Colors.white.withOpacity(0.3) : Colors.white.withOpacity(0.1),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    name[0].toUpperCase(),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: isMobile ? 28 : 32,
                    ),
                  ),
                ),
              ),

              // THE DELETE BUTTON (Fully Visible Fix)
              if (isOwner && !isMe)
                Positioned(
                  right: -2, // Adjusted to sit slightly outside
                  top: -2,   // Adjusted to sit slightly outside
                  child: GestureDetector(
                    onTap: () => _showKickConfirmation(context, memberId, name, lp),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF0A0E27), width: 2), // Outline helps it pop
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 5,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),

              // Owner Star
              if (isMe)
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4ECDC4),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0A0E27), width: 2),
                    ),
                    child: const Icon(Icons.star_rounded, size: 12, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isMe ? lp.translate('me') : shortName,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isMe ? Colors.white : Colors.white70,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ============ INVITE SECTION ============
  Widget _buildInviteSection(
    String myId,
    String roomId,
    List<dynamic> currentMembers,
    LanguageProvider lp,
  ) {
    return Padding(
      padding: _getHorizontalPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            lp.translate('invite_friends'),
            Icons.person_add_alt_1_rounded,
            const Color(0xFFFFD93D),
          ),
          SizedBox(height: _isMobile(context) ? 20 : 28),
          Container(
            constraints: BoxConstraints(
              maxHeight: _isMobile(context) ? 300 : 400,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withOpacity(0.1),
                width: 1.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(myId)
                      .get(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return Container(
                        height: 200,
                        alignment: Alignment.center,
                        child: _buildLoadingIndicator(),
                      );
                    }

                    List allFriends = snapshot.data!['friends'] ?? [];
                    List inviteableFriends = allFriends
                        .where((fId) => !currentMembers.contains(fId))
                        .toList();

                    if (inviteableFriends.isEmpty) {
                      return Container(
                        height: 200,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person_search_rounded,
                                size: _isMobile(context) ? 32 : 40,
                                color: Colors.white.withOpacity(0.3),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              lp.translate('no_friends_to_invite'),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontWeight: FontWeight.w600,
                                fontSize: _isMobile(context) ? 13 : 14,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: EdgeInsets.all(_isMobile(context) ? 12 : 16),
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: inviteableFriends.length,
                      itemBuilder: (context, index) {
                        String fId = inviteableFriends[index];
                        return _buildInviteFriendCard(context, fId, roomId, lp);
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteFriendCard(
    BuildContext context,
    String friendId,
    String roomId,
    LanguageProvider lp,
  ) {
    final isMobile = _isMobile(context);
    
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(friendId).get(),
      builder: (context, fSnap) {
        if (!fSnap.hasData || !fSnap.data!.exists) {
          return const SizedBox.shrink();
        }

        String fName = fSnap.data!['username'] ?? "User";

        return Container(
          margin: EdgeInsets.only(bottom: isMobile ? 8 : 12),
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.1),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: isMobile ? 45 : 50,
                height: isMobile ? 45 : 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4ECDC4), Color(0xFF44A08D)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4ECDC4).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    fName[0].toUpperCase(),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: isMobile ? 18 : 20,
                    ),
                  ),
                ),
              ),
              SizedBox(width: isMobile ? 12 : 16),
              Expanded(
                child: Text(
                  fName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: isMobile ? 14 : 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: isMobile ? 8 : 0),
              ElevatedButton(
                onPressed: () =>
                    RoomService().inviteFriendToRoom(roomId, friendId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4ECDC4),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shadowColor: const Color(0xFF4ECDC4).withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 14 : 20,
                    vertical: isMobile ? 10 : 12,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.send_rounded, size: isMobile ? 14 : 16),
                    SizedBox(width: isMobile ? 4 : 6),
                    Text(
                      lp.translate('invite'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: isMobile ? 12 : 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLockedSection(LanguageProvider lp) {
    final isMobile = _isMobile(context);
    
    return Padding(
      padding: _getHorizontalPadding(context),
      child: Container(
        padding: EdgeInsets.all(isMobile ? 28 : 40),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: Colors.white.withOpacity(0.1),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_person_rounded,
                color: Colors.white.withOpacity(0.3),
                size: isMobile ? 32 : 40,
              ),
            ),
            SizedBox(height: isMobile ? 16 : 20),
            Text(
              lp.translate('owner_only_invite'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: isMobile ? 13 : 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============ HELPER WIDGETS ============
  Widget _buildSectionHeader(
    String title,
    IconData icon,
    Color color,
  ) {
    final isMobile = _isMobile(context);
    
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(isMobile ? 8 : 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: isMobile ? 18 : 20),
        ),
        SizedBox(width: isMobile ? 10 : 12),
        Flexible(
          child: Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 16 : 18,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildGlassIconButton(
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    final isMobile = _isMobile(context);
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
        ),
      ),
      child: IconButton(
        icon: Icon(icon, color: color, size: isMobile ? 18 : 20),
        onPressed: onPressed,
        padding: EdgeInsets.all(isMobile ? 8 : 12),
        constraints: const BoxConstraints(),
      ),
    );
  }

  Widget _buildGradientButton({
    required String text,
    required IconData icon,
    required VoidCallback onPressed,
    bool enabled = true,
  }) {
    final isMobile = _isMobile(context);
    
    return AnimatedOpacity(
      opacity: enabled ? 1.0 : 0.5,
      duration: const Duration(milliseconds: 200),
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF667eea),
          elevation: 10,
          shadowColor: Colors.white.withOpacity(0.5),
          minimumSize: Size(double.infinity, isMobile ? 54 : 60),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isMobile ? 20 : 22),
            SizedBox(width: isMobile ? 8 : 12),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: isMobile ? 14 : 16,
                  letterSpacing: 0.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const CircularProgressIndicator(
      strokeWidth: 3,
      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
    );
  }

  Widget _buildErrorCard(String message) {
    final isMobile = _isMobile(context);
    
    return Container(
      margin: EdgeInsets.all(isMobile ? 20 : 32),
      padding: EdgeInsets.all(isMobile ? 24 : 32),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.red.withOpacity(0.3),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: Colors.red,
            size: isMobile ? 40 : 48,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              color: Colors.white,
              fontSize: isMobile ? 14 : 16,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ============ DIALOGS ============
  void _showMafiaSettings(
    BuildContext context,
    String roomId,
    Map<dynamic, dynamic> settings,
    LanguageProvider lp,
  ) {
    int mafiaCount = settings['mafiaCount'] ?? 1;
    bool hasDoctor = settings['hasDoctor'] ?? true;
    bool hasDetective = settings['hasDetective'] ?? true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1F3A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            lp.translate('mafia_settings'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "${lp.translate('mafia_count')}: $mafiaCount",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Slider(
                        value: mafiaCount.toDouble(),
                        min: 1,
                        max: 3,
                        divisions: 2,
                        activeColor: const Color(0xFF667eea),
                        onChanged: (v) =>
                            setDialogState(() => mafiaCount = v.toInt()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildSettingToggle(
                  lp.translate('include_doctor'),
                  hasDoctor,
                  (v) => setDialogState(() => hasDoctor = v),
                ),
                const SizedBox(height: 8),
                _buildSettingToggle(
                  lp.translate('include_detective'),
                  hasDetective,
                  (v) => setDialogState(() => hasDetective = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(lp.translate('cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667eea),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                FirebaseFirestore.instance
                    .collection('rooms')
                    .doc(roomId)
                    .update({
                  'mafiaSettings': {
                    'mafiaCount': mafiaCount,
                    'hasDoctor': hasDoctor,
                    'hasDetective': hasDetective,
                  }
                });
                Navigator.pop(context);
              },
              child: Text(lp.translate('save')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingToggle(String label, bool value, Function(bool) onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF4ECDC4),
          ),
        ],
      ),
    );
  }

  void _showKickConfirmation(
    BuildContext context,
    String memberId,
    String username,
    LanguageProvider lp,
  ) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F3A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Text(
          lp.translate('kick'),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          "${lp.translate('kick_confirm')} ($username)?",
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(lp.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              RoomService().kickMember(widget.roomId, memberId);
              Navigator.pop(c);
            },
            child: Text(lp.translate('kick')),
          ),
        ],
      ),
    );
  }

  void _deleteRoom(BuildContext context, LanguageProvider lp) async {
    bool confirm = await showDialog(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              lp.translate('delete_room_title'),
              style: const TextStyle(color: Colors.white),
            ),
            content: const Text(
              'This action cannot be undone.',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(lp.translate('cancel')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(c, true),
                child: Text(lp.translate('delete')),
              ),
            ],
          ),
        ) ??
        false;
        
    if (confirm && mounted) {
      await RoomService().deleteRoom(widget.roomId);
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  void _leaveRoom(BuildContext context, LanguageProvider lp) async {
    bool confirm = await showDialog(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: const Color(0xFF1A1F3A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              lp.translate('leave_room'),
              style: const TextStyle(color: Colors.white),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(lp.translate('cancel')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(c, true),
                child: Text(lp.translate('leave')),
              ),
            ],
          ),
        ) ??
        false;
        
    if (confirm && mounted) {
      await RoomService().leaveRoom(widget.roomId);
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  void _handleGameAction(
    BuildContext context,
    bool isOwner,
    String activeGame,
    String? gameState,
    String roomId,
    Map<String, dynamic> roomData,
    String myId,
  ) async {
    if (gameState == 'lobby') {
      if (!isOwner) return;
      
      if (activeGame == "Mafia") {
        await MafiaService().startMafiaGame(roomId, roomData['members']);
      } else if (activeGame == "Spyfall") {
        await SpyfallService().startSpyfallGame(roomId, roomData['members']);
      } else if (activeGame == "Uno") {
        await UnoService().startUnoGame(roomId, roomData['members']);
      } else if (activeGame == "Skyjo") {
        await SkyjoService().startSkyjoGame(roomId, roomData['members']);
      } else if (activeGame == "Quoridor") {
        await QuoridorService().startGame(roomId, roomData['members']);
      } else if (activeGame == "Trivia") {
        await FirebaseFirestore.instance
            .collection('rooms')
            .doc(roomId)
            .update({'gameState': 'playing', 'gameData': {}});
      }
    } else {
      if (!mounted) return;
      
      Widget page;
      if (activeGame == "Mafia") {
        page = MafiaGamePage(roomId: roomId);
      } else if (activeGame == "Spyfall") {
        page = SpyfallGamePage(roomId: roomId, myId: myId);
      } else if (activeGame == "Uno") {
        page = UnoGamePage(roomId: roomId);
      } else if (activeGame == "Skyjo") {
        page = SkyjoGamePage(roomId: roomId);
      } else if (activeGame == "Quoridor") {
        page = QuoridorGamePage(roomId: roomId);
      } else if (activeGame == "Trivia") {
        page = TriviaGamePage(roomId: roomId, myId: myId);
      } else {
        return;
      }
      
      Navigator.push(
        context,
        MaterialPageRoute(builder: (c) => page),
      );
    }
  }
}
