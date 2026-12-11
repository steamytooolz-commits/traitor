import '../engine/game_engine.dart';
import '../models/player.dart';

/// A vote from an AI player.
class AiVote {
  AiVote(this.targetId, this.reason);

  final String targetId;
  final String reason;
}

/// Everything the AI needs to say and do. Two implementations:
/// [HeuristicBrain] (always works) and [LlmBrain] (on-device model).
abstract class AiBrain {
  /// A Round Table speech, in the speaker's voice.
  Future<String> speech(GameState state, Player speaker);

  /// Who the speaker votes for, and a short spoken reason.
  Future<AiVote> vote(GameState state, Player voter);

  /// Traitor talk before the murder. [traitors] are the Traitors in play.
  Future<String> murderTalk(
    GameState state,
    Player speaker,
    List<Player> traitors,
  );

  /// Reaction at breakfast, when the group learns who left.
  Future<String> breakfastReaction(
    GameState state,
    Player speaker, {
    required Player? victim,
    required bool murderHappened,
  });

  /// The endgame choice of one AI player.
  Future<bool> wantsBanishAgain(GameState state, Player speaker);
}

/// True when the game runs without a model, or the model is too slow.
bool isAiSide(Player p) => !p.isPlayer;
