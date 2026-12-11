import 'dart:convert';
import 'dart:math';

import '../engine/game_engine.dart';
import '../models/player.dart';
import 'brain.dart';
import 'model_manager.dart';

/// The on-device model brain. Each call asks for one small JSON object.
/// Every failure, timeout or odd answer falls back to [fallback], so the
/// game keeps going on any phone.
class LlmBrain implements AiBrain {
  LlmBrain({
    required this.models,
    required this.fallback,
    Random? rng,
  }) : _rng = rng ?? Random();

  final ModelManager models;
  final AiBrain fallback;
  final Random _rng;

  int llmCalls = 0;
  int fallbackCalls = 0;

  String get label => llmCalls == 0 && fallbackCalls == 0
      ? 'on-device AI ready'
      : 'on-device AI used $llmCalls times, fast brain $fallbackCalls times';

  // ------------------------------------------------------------ prompt bits

  String _castLine(GameState s, Player speaker) {
    final parts = <String>[];
    for (final p in s.alive) {
      final mark = p.id == speaker.id ? '*' : '';
      parts.add('$mark${p.firstName}');
    }
    return parts.join(', ');
  }

  String _goneLine(GameState s) {
    final gone = s.dead;
    if (gone.isEmpty) return 'none';
    return gone
        .map((p) =>
            '${p.firstName} (${p.role.label}, ${p.exit.name})')
        .join('; ');
  }

  String _whoAmI(Player p, GameState s) {
    final side = p.role == Role.traitor ? 'Traitor' : 'Faithful';
    final partner = s.alive
        .where((o) => o.role == Role.traitor && o.id != p.id)
        .map((o) => o.firstName)
        .toList();
    final extra = partner.isEmpty ? '' : ' PARTNER: ${partner.join(', ')}.';
    return 'YOU: ${p.name}, ${p.age}, ${p.job}. ${p.personality} '
        'Style: ${p.voice}. SIDE (secret): $side.$extra';
  }

  String _recent(GameState s) {
    final lines = <String>[];
    if (s.lastBanishedId != null) {
      final p = s.byId(s.lastBanishedId);
      if (p != null) {
        lines.add('Last banished: ${p.firstName} (${p.role.label}).');
      }
    }
    if (s.lastMurderedId != null) {
      final p = s.byId(s.lastMurderedId);
      if (p != null) lines.add('Last murdered: ${p.firstName}.');
    }
    if (s.lastShieldId != null) {
      final p = s.byId(s.lastShieldId);
      if (p != null) lines.add('Shield went to: ${p.firstName}.');
    }
    for (final v in s.lastVotes.take(6)) {
      final a = s.byId(v.voterId);
      final b = s.byId(v.targetId);
      if (a != null && b != null) {
        lines.add('${a.firstName} voted ${b.firstName}.');
      }
    }
    return lines.isEmpty ? 'nothing yet' : lines.join(' ');
  }

  /// Pulls the first JSON object out of a model answer.
  Map<String, dynamic>? _json(String? raw) {
    if (raw == null) return null;
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    final text = raw.substring(start, end + 1);
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> _ask(String prompt) async {
    if (!models.wantsLlm) return null;
    final raw = await models.complete(prompt);
    final map = _json(raw);
    if (map == null) {
      fallbackCalls += 1;
      return null;
    }
    llmCalls += 1;
    return map;
  }

  String? _clean(Object? value) {
    if (value is! String) return null;
    var text = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length > 240) text = '${text.substring(0, 240)}.';
    return text.isEmpty ? null : text;
  }

  // ---------------------------------------------------------------- speech

  @override
  Future<String> speech(GameState state, Player speaker) async {
    final s = state;
    final prompt = 'GAME: The Traitors, a castle game. Round Table time.\n'
        '${_whoAmI(speaker, s)}\n'
        'ALIVE: ${_castLine(s, speaker)}\n'
        'OUT: ${_goneLine(s)}\n'
        'NEWS: ${_recent(s)}\n'
        'TASK: Say your Round Table speech. Name one player you suspect. '
        'If you are a Traitor, lie well and deflect. Defend yourself if the '
        'room is warm on you. Two short sentences, plain English.\n'
        'JSON ONLY: {"say":"your speech","why":"your reason in 6 words"}';
    final map = await _ask(prompt);
    final say = _clean(map?['say']);
    if (say == null) {
      fallbackCalls += 1;
      return fallback.speech(s, speaker);
    }
    return say;
  }

  // ------------------------------------------------------------------ vote

  @override
  Future<AiVote> vote(GameState state, Player voter) async {
    final s = state;
    final names = s.alive
        .where((p) => p.id != voter.id)
        .map((p) => p.firstName)
        .join(', ');
    final prompt = 'GAME: The Traitors, a castle game. Round Table vote.\n'
        '${_whoAmI(voter, s)}\n'
        'VOTE FOR ONE OF: $names\n'
        'OUT: ${_goneLine(s)}\n'
        'NEWS: ${_recent(s)}\n'
        'TASK: Pick one player to banish. Stay in character. '
        'If you are a Traitor, do not vote your partner unless they are lost.\n'
        'JSON ONLY: {"vote":"FirstName","why":"short spoken reason"}';
    final map = await _ask(prompt);
    final voteName = _clean(map?['vote']);
    final why = _clean(map?['why']);
    if (voteName == null || why == null) {
      fallbackCalls += 1;
      return fallback.vote(s, voter);
    }
    final target = s.byName(voteName);
    final legal = target != null &&
        target.alive &&
        target.id != voter.id;
    if (!legal) {
      fallbackCalls += 1;
      return fallback.vote(s, voter);
    }
    return AiVote(target.id, why);
  }

  // ------------------------------------------------------------ murder talk

  @override
  Future<String> murderTalk(
    GameState state,
    Player speaker,
    List<Player> traitors,
  ) async {
    final s = state;
    final traitorIds = traitors.map((t) => t.id).toSet();
    final targets =
        s.alive.where((p) => !traitorIds.contains(p.id)).map((p) => p.firstName);
    if (targets.isEmpty) {
      return 'There is nobody left to take.';
    }
    final prompt = 'GAME: The Traitors, a castle game. Night in the tower.\n'
        '${_whoAmI(speaker, s)}\n'
        'YOU CAN MURDER: ${targets.join(', ')}\n'
        'NEWS: ${_recent(s)}\n'
        'TASK: Agree a murder with your fellow Traitor. In one or two short '
        'sentences, name the victim and say why.\n'
        'JSON ONLY: {"say":"your line in the tower"}';
    final map = await _ask(prompt);
    final say = _clean(map?['say']);
    if (say == null) {
      fallbackCalls += 1;
      return fallback.murderTalk(s, speaker, traitors);
    }
    return say;
  }

  // ------------------------------------------------------------- breakfast

  @override
  Future<String> breakfastReaction(
    GameState state,
    Player speaker, {
    required Player? victim,
    required bool murderHappened,
  }) async {
    final s = state;
    final prompt = 'GAME: The Traitors, a castle game. Breakfast.\n'
        '${_whoAmI(speaker, s)}\n'
        'MORNING NEWS: ${murderHappened && victim != null ? '${victim.firstName} was murdered last night.' : 'No one was murdered. A shield blocked it.'}\n'
        'ALIVE: ${_castLine(s, speaker)}\n'
        'TASK: One short reaction. Show feeling, and point a little suspicion.\n'
        'JSON ONLY: {"say":"your reaction"}';
    final map = await _ask(prompt);
    final say = _clean(map?['say']);
    if (say == null) {
      fallbackCalls += 1;
      return fallback.breakfastReaction(
        s,
        speaker,
        victim: victim,
        murderHappened: murderHappened,
      );
    }
    return say;
  }

  // ---------------------------------------------------------------- finale

  @override
  Future<bool> wantsBanishAgain(GameState state, Player speaker) async {
    final s = state;
    final names =
        s.alive.where((p) => p.id != speaker.id).map((p) => p.firstName);
    final prompt = 'GAME: The Traitors, a castle game. Finale.\n'
        '${_whoAmI(speaker, s)}\n'
        'STILL IN: ${names.join(', ')}\n'
        'TASK: The game can end now, or you can banish again. '
        'If any Traitor is left at the end, the Traitors take the pot. '
        'Answer as your character.\n'
        'JSON ONLY: {"again":true} or {"again":false}';
    final map = await _ask(prompt);
    final value = map?['again'];
    if (value is! bool) {
      fallbackCalls += 1;
      return fallback.wantsBanishAgain(s, speaker);
    }
    // Keep the endgame from running forever on random model answers.
    if (_rng.nextDouble() < 0.15) {
      return fallback.wantsBanishAgain(s, speaker);
    }
    return value;
  }
}
