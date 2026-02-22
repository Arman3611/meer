import 'dart:collection';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart'; // For Colors

class QuoridorService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // --- START GAME (2-6 Players) ---
  Future<void> startGame(String roomId, List<dynamic> memberIds) async {
    // 1. Select max 6 Active Players
    List<dynamic> activePlayers = memberIds.take(6).toList();
    
    // 2. Setup Pawns
    Map<String, dynamic> pawns = {};
    
    // Colors for up to 6 players (Wood tones & Distinct colors)
    List<String> colors = ['brown', 'red', 'blue', 'green', 'orange', 'purple'];
    
    for (int i = 0; i < activePlayers.length; i++) {
      String uid = activePlayers[i];
      Map<String, dynamic> config = _getStartConfig(i, activePlayers.length);
      
      pawns[uid] = {
        'r': config['r'],
        'c': config['c'],
        'goal': config['goal'], // target row or col index
        'axis': config['axis'], // 'row' or 'col' (which axis to check for win)
        'walls': (activePlayers.length == 2) ? 10 : 5, // Fewer walls for more players
        'color': colors[i],
      };
    }

    await _db.collection('rooms').doc(roomId).update({
      'activeGame': 'Quoridor',
      'gameState': 'playing',
      'turn': activePlayers[0],
      'gameData': {
        'pawns': pawns,
        'walls': [],
        'winner': null,
        'activePlayers': activePlayers, // List of non-spectators
      }
    });
  }

  // --- CONFIG HELPER ---
  Map<String, dynamic> _getStartConfig(int index, int totalPlayers) {
    // Standard 9x9 Grid (Indices 0-8)
    // Center is 4
    
    // P1: Bottom (8,4) -> Up
    if (index == 0) return {'r': 8, 'c': 4, 'goal': 0, 'axis': 'row'};
    
    // P2: Top (0,4) -> Down
    if (index == 1) return {'r': 0, 'c': 4, 'goal': 8, 'axis': 'row'};
    
    // P3: Left (4,0) -> Right
    if (index == 2) return {'r': 4, 'c': 0, 'goal': 8, 'axis': 'col'};
    
    // P4: Right (4,8) -> Left
    if (index == 3) return {'r': 4, 'c': 8, 'goal': 0, 'axis': 'col'};
    
    // P5: Bottom Offset (8, 2) -> Up
    if (index == 4) return {'r': 8, 'c': 2, 'goal': 0, 'axis': 'row'};
    
    // P6: Top Offset (0, 6) -> Down
    if (index == 5) return {'r': 0, 'c': 6, 'goal': 8, 'axis': 'row'};

    return {'r': 8, 'c': 4, 'goal': 0, 'axis': 'row'}; // Fallback
  }

  // --- ACTIONS ---

  Future<void> movePawn(String roomId, int r, int c) async {
    String myId = _auth.currentUser!.uid;
    var data = await _getRoomData(roomId);
    
    // Spectator Check: If myId is not in activePlayers, ignore
    List<dynamic> activePlayers = data!['gameData']['activePlayers'] ?? [];
    if (!activePlayers.contains(myId)) return; 

    if (data['turn'] != myId) return;

    var gameData = data['gameData'];
    var pawns = gameData['pawns'];
    var myPawn = pawns[myId];
    List<dynamic> walls = gameData['walls'] ?? [];

    if (_isValidMove(myPawn['r'], myPawn['c'], r, c, pawns, walls)) {
      pawns[myId]['r'] = r;
      pawns[myId]['c'] = c;

      // Check Win
      bool won = false;
      if (myPawn['axis'] == 'row' && r == myPawn['goal']) won = true;
      if (myPawn['axis'] == 'col' && c == myPawn['goal']) won = true;

      if (won) {
        await _db.collection('rooms').doc(roomId).update({'winner': myId});
      } else {
        await _passTurn(roomId, data, pawns, walls);
      }
    }
  }

  Future<void> placeWall(String roomId, int r, int c, int orientation) async {
    String myId = _auth.currentUser!.uid;
    var data = await _getRoomData(roomId);
    
    // Spectator Check
    List<dynamic> activePlayers = data!['gameData']['activePlayers'] ?? [];
    if (!activePlayers.contains(myId)) return;

    if (data['turn'] != myId) return;

    var gameData = data['gameData'];
    var pawns = gameData['pawns'];
    List<dynamic> walls = List.from(gameData['walls'] ?? []);

    if (pawns[myId]['walls'] <= 0) return;
    if (!_isValidWallPlacement(r, c, orientation, walls)) return;

    var newWall = {'r': r, 'c': c, 'o': orientation};
    walls.add(newWall);

    // Ensure ALL players still have a path
    bool allPathsClear = true;
    for (String pid in pawns.keys) {
      if (!_hasPathToGoal(pid, pawns, walls)) {
        allPathsClear = false;
        break;
      }
    }

    if (allPathsClear) {
      pawns[myId]['walls'] = (pawns[myId]['walls'] as int) - 1;
      await _passTurn(roomId, data, pawns, walls);
    }
  }

  // --- LOGIC HELPERS (Unchanged from previous, included for completeness) ---

  bool _isValidMove(int currR, int currC, int newR, int newC, Map pawns, List walls) {
    // Check if another pawn is already there
    for (var p in pawns.values) {
      if (p['r'] == newR && p['c'] == newC) return false; // Occupied
    }

    int dr = (currR - newR).abs();
    int dc = (currC - newC).abs();
    
    // Standard move (1 step)
    if ((dr == 1 && dc == 0) || (dr == 0 && dc == 1)) {
      return !_isBlockedByWall(currR, currC, newR, newC, walls);
    }
    
    // Jump logic (Optional implementation - basic adjacency for now)
    return false;
  }

  bool _isBlockedByWall(int r1, int c1, int r2, int c2, List walls) {
    for (var w in walls) {
      int wr = w['r'], wc = w['c'], wo = w['o'];
      if (c1 == c2) { // Vertical Move
        if (wo == 0 && (wc == c1 || wc == c1 - 1)) {
          if (r1 < r2 && wr == r1) return true;
          if (r1 > r2 && wr == r2) return true;
        }
      } else if (r1 == r2) { // Horizontal Move
        if (wo == 1 && (wr == r1 || wr == r1 - 1)) {
          if (c1 < c2 && wc == c1) return true;
          if (c1 > c2 && wc == c2) return true;
        }
      }
    }
    return false;
  }

  bool _isValidWallPlacement(int r, int c, int o, List walls) {
    if (r < 0 || r > 7 || c < 0 || c > 7) return false;
    for (var w in walls) {
      if (w['r'] == r && w['c'] == c) return false;
      if (o == 0 && w['o'] == 0 && w['r'] == r && (w['c'] == c-1 || w['c'] == c+1)) return false;
      if (o == 1 && w['o'] == 1 && w['c'] == c && (w['r'] == r-1 || w['r'] == r+1)) return false;
    }
    return true;
  }

  bool _hasPathToGoal(String uid, Map pawns, List walls) {
    var pawn = pawns[uid];
    int startR = pawn['r'];
    int startC = pawn['c'];
    int target = pawn['goal'];
    String axis = pawn['axis'];

    List<List<int>> queue = [[startR, startC]];
    Set<String> visited = {"$startR,$startC"};

    while (queue.isNotEmpty) {
      var curr = queue.removeAt(0);
      int r = curr[0], c = curr[1];

      if (axis == 'row' && r == target) return true;
      if (axis == 'col' && c == target) return true;

      List<List<int>> moves = [[r-1, c], [r+1, c], [r, c-1], [r, c+1]];
      for (var m in moves) {
        int nr = m[0], nc = m[1];
        if (nr >= 0 && nr <= 8 && nc >= 0 && nc <= 8) {
          if (!_isBlockedByWall(r, c, nr, nc, walls)) {
            String key = "$nr,$nc";
            if (!visited.contains(key)) {
              visited.add(key);
              queue.add([nr, nc]);
            }
          }
        }
      }
    }
    return false;
  }

  Future<void> _passTurn(String roomId, Map<String, dynamic> roomData, Map pawns, List walls) async {
    List<dynamic> activePlayers = roomData['gameData']['activePlayers'];
    String currentTurn = roomData['turn'];
    int nextIdx = (activePlayers.indexOf(currentTurn) + 1) % activePlayers.length;
    
    await _db.collection('rooms').doc(roomId).update({
      'gameData.pawns': pawns,
      'gameData.walls': walls,
      'turn': activePlayers[nextIdx],
    });
  }

  Future<Map<String, dynamic>?> _getRoomData(String roomId) async {
    var snap = await _db.collection('rooms').doc(roomId).get();
    return snap.data();
  }
}