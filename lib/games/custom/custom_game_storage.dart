import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../stats/stats_storage.dart';
import '../game_type.dart';

/// Persists the games the user created and keeps [GameType.userGames] in step.
class CustomGameStorage {
  static const String _key = 'custom_games';

  /// Loads the custom games into [GameType.userGames]; call before anything
  /// looks up a game by id.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    GameType.userGames = decode(prefs.getString(_key));
  }

  /// Adds [game], or replaces the game with the same id.
  static Future<void> save(GameType game) async {
    final games = [...GameType.userGames];
    final i = games.indexOf(game);
    if (i == -1) {
      games.add(game);
    } else {
      games[i] = game;
    }
    await replaceAll(games);
  }

  /// Deletes [game] and its statistics.
  static Future<void> delete(GameType game) async {
    await replaceAll(GameType.userGames.where((g) => g != game).toList());
    await StatsStorage.clear(game);
  }

  static Future<void> replaceAll(List<GameType> games) async {
    GameType.userGames = games;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(games.map((g) => g.toJson()).toList()));
  }

  /// Games that can't be read are skipped.
  static List<GameType> decode(String? raw) {
    if (raw == null) return [];
    final games = <GameType>[];
    try {
      for (final g in jsonDecode(raw) as List) {
        try {
          games.add(GameType.fromJson(g as Map<String, dynamic>));
        } catch (_) {}
      }
    } catch (_) {}
    return games;
  }

  /// A new unique game id.
  static String newId() => 'custom:${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}
