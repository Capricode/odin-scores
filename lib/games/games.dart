import 'package:flutter/material.dart';

import '../models/player.dart';
import '../stats/game_record.dart';
import '../stats/stats_calculator.dart';
import '../utils/game_state_storage.dart';
import 'custom/custom_game_screen.dart';
import 'custom/custom_stats.dart';
import 'forest_shuffle/forest_shuffle_screen.dart';
import 'forest_shuffle/forest_shuffle_stats.dart';
import 'game_type.dart';
import 'odin/odin_game_screen.dart';
import 'odin/odin_saved_game.dart';
import 'odin/odin_stats.dart';
import 'sen/sen_game_screen.dart';
import 'sen/sen_stats.dart';

/// Connects each [GameType] to its screens and game-specific statistics.

Widget gameScreen(GameType game, List<Player> players) {
  if (game == GameType.odin) return OdinGameScreen(initialPlayers: players);
  if (game == GameType.forestShuffle) return ForestShuffleScreen(initialPlayers: players);
  if (game == GameType.sen) return SenGameScreen(initialPlayers: players);
  return CustomGameScreen(gameType: game, initialPlayers: players);
}

/// The screen for a game that was in progress when the app closed, or null
/// when the saved state can't be used.
Widget? resumeScreen(SavedSession session) {
  try {
    if (session.game == GameType.odin) {
      final saved = SavedGame.fromJson(session.state);
      return saved.players.length < 2 ? null : OdinGameScreen(savedGame: saved);
    }
    if (session.game == GameType.forestShuffle) {
      final saved = ForestShuffleSavedGame.fromJson(session.state);
      return saved.players.length < 2 ? null : ForestShuffleScreen(savedGame: saved);
    }
    if (session.game == GameType.sen) {
      final saved = SenGame.fromJson(session.state);
      return saved.players.length < 2 ? null : SenGameScreen(savedGame: saved);
    }
    // Custom games carry their own rules, so they resume even when the game
    // type was deleted meanwhile.
    final saved = CustomGame.fromJson(session.state);
    return saved.players.isEmpty ? null : CustomGameScreen(savedGame: saved);
  } catch (_) {
    return null;
  }
}

List<RecordLine> recordLines(GameType game, List<GameRecord> games) {
  if (game == GameType.odin) return OdinStats.recordLines(games);
  if (game == GameType.forestShuffle) return ForestShuffleStats.recordLines(games);
  if (game == GameType.sen) return SenStats.recordLines(games);
  return CustomStats.recordLines(game, games);
}
