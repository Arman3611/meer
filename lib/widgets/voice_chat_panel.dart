import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/language_provider.dart';

class VoiceChatPanel extends StatefulWidget {
  final String roomId;
  final String userId;
  final String username;

  const VoiceChatPanel({
    super.key,
    required this.roomId,
    required this.userId,
    required this.username,
  });

  @override
  State<VoiceChatPanel> createState() => _VoiceChatPanelState();
}

class _VoiceChatPanelState extends State<VoiceChatPanel> {
  // --- CONFIGURATION ---
  static const String _appId = "e7f6e9aeecf14b2ba10e3f40be9f56e7"; 
  
  late RtcEngine _engine;
  bool _isJoined = false;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isInitialized = false;
  
  // --- SAFETY LOCKS ---
  bool _hasAppearedInList = false; 
  bool _isProcessingKick = false;
  
  // --- NEW FIX: PREVENTS "REMOVED" MESSAGE WHEN LEAVING ---
  bool _isLeavingVoluntarily = false; 

  Set<int> _remoteUsers = {}; 

  @override
  void initState() {
    super.initState();
    _initAgora();
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }

  Future<void> _cleanup() async {
    if (_isJoined) {
      // Set flag to avoid kick message during dispose
      _isLeavingVoluntarily = true; 
      await _removeSelfFromDatabase();
      await _engine.leaveChannel();
    }
    await _engine.release();
  }

  // 1. INITIALIZE
  Future<void> _initAgora() async {
    try {
      if (!kIsWeb) {
        var status = await Permission.microphone.request();
        if (!status.isGranted) return;
      }

      _engine = createAgoraRtcEngine();
      
      await _engine.initialize(RtcEngineContext(
        appId: _appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        areaCode: AreaCode.areaCodeGlob.value(),
      ));
      
      await _engine.setParameters("{\"che.audio.custom_payload_type\":78}");
      await _engine.enableAudio();

      _engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) async {
            if (mounted) {
              setState(() => _isJoined = true);
              await _addSelfToDatabase();
              
              if (kIsWeb) {
                await _engine.enableLocalAudio(true);
              } else {
                await _engine.setEnableSpeakerphone(_isSpeakerOn);
              }
            }
          },
          onUserJoined: (connection, remoteUid, elapsed) {
            if (mounted) setState(() => _remoteUsers.add(remoteUid));
          },
          onUserOffline: (connection, remoteUid, reason) {
            if (mounted) setState(() => _remoteUsers.remove(remoteUid));
          },
        ),
      );
      
      setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint("Init Error: $e");
    }
  }

  // 2. JOIN
  Future<void> _joinChannel() async {
    if (!_isInitialized) return;

    try {
      // Reset flags before joining
      setState(() {
        _isLeavingVoluntarily = false;
        _isProcessingKick = false;
        _hasAppearedInList = false;
      });

      String token = "007eJxTYGj6217XsHTJ9aeGRpFZK25ytrz0nHFnc+gHrs9SDcz9H3YqMJgZmFkkmSWaGpgnWpqkpJlYpJlZmKcZJSUbpiUlploaXJmcn9kQyMhg99KIhZEBAkF8NoaK1KrEvEwGBgBOeCLE"; 
      String channelName = "xezani"; 

      ChannelMediaOptions options = const ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        publishMicrophoneTrack: true,
        autoSubscribeAudio: true,
      );

      await _engine.joinChannel(
        token: token, 
        channelId: channelName, 
        uid: 0, 
        options: options,
      );
    } catch (e) {
      debugPrint("Join Error: $e");
    }
  }

  // 3. LEAVE (VOLUNTARY)
  Future<void> _leaveChannel() async {
    // --- FIX: Tell the app "I am leaving on purpose" ---
    setState(() => _isLeavingVoluntarily = true);

    await _engine.leaveChannel();
    await _removeSelfFromDatabase();
    
    if (mounted) {
      final lp = Provider.of<LanguageProvider>(context, listen: false);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lp.translate('left_voice_chat')),
          backgroundColor: Colors.grey.shade700,
          duration: const Duration(seconds: 2),
        ),
      );

      setState(() {
        _isJoined = false;
        _remoteUsers.clear();
        _hasAppearedInList = false;
        _isProcessingKick = false;
        _isMuted = false;
        // Keep _isLeavingVoluntarily true for a moment so stream doesn't trigger
      });
    }
  }

  // 4. DATABASE
  Future<void> _addSelfToDatabase() async {
    await FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).update({
      'voiceUsers': FieldValue.arrayUnion([widget.userId])
    });
  }

  Future<void> _removeSelfFromDatabase() async {
    await FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).update({
      'voiceUsers': FieldValue.arrayRemove([widget.userId])
    });
  }

  Future<void> _kickMember(String memberId) async {
    await FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).update({
      'voiceUsers': FieldValue.arrayRemove([memberId])
    });
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    _engine.muteLocalAudioStream(_isMuted);
  }

  void _toggleSpeaker() {
    if (kIsWeb) return;
    setState(() => _isSpeakerOn = !_isSpeakerOn);
    _engine.setEnableSpeakerphone(_isSpeakerOn);
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
      builder: (context, snapshot) {
        
        List<dynamic> voiceUsers = [];
        String ownerId = "";

        if (snapshot.hasData && snapshot.data!.data() != null) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          voiceUsers = data['voiceUsers'] ?? [];
          ownerId = data['createdBy'] ?? "";
          
          bool isInList = voiceUsers.contains(widget.userId);

          // A. Safety Check: Wait until we appear in list
          if (_isJoined && isInList && !_hasAppearedInList) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _hasAppearedInList = true);
            });
          }

          // B. KICK DETECTION
          // Added check: && !_isLeavingVoluntarily
          if (_isJoined && 
              _hasAppearedInList && 
              !isInList && 
              !_isProcessingKick && 
              !_isLeavingVoluntarily) { // <--- THIS PREVENTS THE ERROR
            
            _isProcessingKick = true;

            WidgetsBinding.instance.addPostFrameCallback((_) async {
              if (!mounted) return;
              
              // Force Silence & Exit
              await _engine.muteLocalAudioStream(true);
              await _engine.muteAllRemoteAudioStreams(true);
              await _engine.disableAudio(); 
              await _engine.leaveChannel();
              
              if (mounted) {
                setState(() {
                  _isJoined = false;
                  _hasAppearedInList = false;
                  _isProcessingKick = false;
                  _isMuted = false;
                });
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(lp.translate('removed_from_chat')), 
                    backgroundColor: Colors.red
                  ),
                );
              }
              await _engine.enableAudio();
            });
          }
        }

        bool isMeOwner = (widget.userId == ownerId);
        int onlineCount = voiceUsers.length;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 15, offset: const Offset(0, 5))
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(lp, onlineCount),
              
              if (onlineCount > 0) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: voiceUsers.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 16),
                    itemBuilder: (context, index) {
                      return _buildUserAvatar(voiceUsers[index], isMeOwner);
                    },
                  ),
                ),
              ]
            ],
          ),
        );
      },
    );
  }

  // --- UI COMPONENTS ---
  Widget _buildHeader(LanguageProvider lp, int count) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _isJoined ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.mic, color: _isJoined ? Colors.green : Colors.grey, size: 24),
        ),
        const SizedBox(width: 12),
        
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    lp.translate('voice_chat_title'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(6)),
                      child: Text("$count", style: TextStyle(color: Colors.green.shade700, fontSize: 10, fontWeight: FontWeight.bold)),
                    )
                  ]
                ],
              ),
              const SizedBox(height: 2),
              Text(
                _isJoined ? lp.translate('connected') : lp.translate('join_hint'),
                style: TextStyle(
                  color: _isJoined ? Colors.green : Colors.grey.shade600,
                  fontSize: 12,
                  fontWeight: _isJoined ? FontWeight.w600 : FontWeight.normal
                ),
              ),
            ],
          ),
        ),

        if (!_isJoined)
          ElevatedButton(
            onPressed: _isInitialized ? _joinChannel : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: Text(_isInitialized ? lp.translate('join_btn') : "Loading..."),
          )
        else
          Row(
            children: [
              _buildIconButton(
                icon: _isMuted ? Icons.mic_off : Icons.mic,
                color: _isMuted ? Colors.red : Colors.blue,
                onTap: _toggleMute,
              ),
              if (!kIsWeb) ...[
                const SizedBox(width: 8),
                _buildIconButton(
                  icon: _isSpeakerOn ? Icons.volume_up : Icons.phone_in_talk,
                  color: _isSpeakerOn ? Colors.blue : Colors.grey,
                  onTap: _toggleSpeaker,
                ),
              ],
              const SizedBox(width: 8),
              _buildIconButton(
                icon: Icons.call_end,
                color: Colors.red,
                bgColor: Colors.red.withOpacity(0.1),
                onTap: _leaveChannel, 
              ),
            ],
          )
      ],
    );
  }

  Widget _buildUserAvatar(String uid, bool isMeOwner) {
    bool isMe = uid == widget.userId;
    
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snapshot) {
        String name = "Loading...";
        if (snapshot.hasData && snapshot.data != null) {
          name = snapshot.data!.get('username') ?? "Unknown";
        }

        return Stack(
          alignment: Alignment.topRight,
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: isMe ? Colors.green : Colors.transparent, width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.blue.shade50,
                    child: Icon(Icons.person, color: Colors.blue.shade400, size: 28),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 60,
                  child: Text(
                    isMe ? "You" : name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11, 
                      fontWeight: FontWeight.w600,
                      color: isMe ? Colors.green.shade700 : Colors.black87
                    ),
                  ),
                ),
              ],
            ),

            if (isMeOwner && !isMe)
              Positioned(
                right: 0,
                top: 0,
                child: GestureDetector(
                  onTap: () => _kickMember(uid),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                    ),
                    child: const Icon(Icons.remove_circle, color: Colors.red, size: 16),
                  ),
                ),
              ),
              
            if (isMe && _isMuted)
              Positioned(
                right: 0,
                bottom: 20,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                  child: const Icon(Icons.mic_off, color: Colors.white, size: 10),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildIconButton({required IconData icon, required Color color, Color? bgColor, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor ?? color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }
}