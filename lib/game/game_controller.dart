import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/brain.dart';
import '../ai/llm_brain.dart';
import '../ai/model_manager.dart';
import '../engine/game_engine.dart';
import '../models/log_entry.dart';
import '../models/mission.dart';
import '../models/player.dart';

/// The step the player sees on screen. One step, one clear action.
enum GameStep { intro, breakfast, mission, roundTable, night, finale, over }

class MissionResult {
  MissionResult({
    required this.title,
    required this.success,
    required this.gain,
    required this.line,
    required this.shieldId,
    required this.optionLabel,
  });

  final String title;
  final bool success;
  final int gain;
  final String line;
  final String? shieldId;
  final String optionLabel;
}

/// Runs one game of Traitor: engine, AI pacing, saves.
class GameController extends ChangeNotifier {
  GameController({
    required this.models,
    required this.fastBrain,
    required this.llmBrain,
    Random? rng,
  }) : _rng = rng ?? Random();

  final ModelManager models;
  final AiBrain fastBrain;
  final LlmBrain llmBrain;
  final Random _rng;

  static const String _saveKey = 'traitor_save_v1';

  GameState? state;
  GameEngine? engine;
  GameStep step = GameStep.intro;

  String? missionId;
  MissionResult? missionResult;
  bool shieldAnnounced = false;

  // Round Table
  final List<VoteRecord> tableVotes = [];
  final List<VoteRecord> runoffVotes = [];
  List<String> runoffCandidates = [];
  bool inRunoff = false;
  bool speechesRunning = false;
  bool speechesDone = false;
  bool playerVoted = false;
  bool aiVotesRunning = false;
  bool votesReady = false;
  int revealedCount = 0;
  Player? banishedToday;
  bool tieAtRandom = false;
  bool roundTableIsFinale = false;

  // Night
  bool nightTalkRunning = false;
  String? nightLine;
  bool recruitOfferPending = false;
  bool recruitUltimatum = false;
  bool nightIsOver = false;

  // Finale
  final Map<String, bool> finaleChoices = {};
  int finaleRevealed = 0;
  bool finaleVoteOpen = true;
  bool? playerFinaleChoice;

  final Stopwatch _speechBudget = Stopwatch();
  int llmCallsThisTable = 0;

  bool busy = false;
  String? status;

  bool get hasRun => state != null;

  // ------------------------------------------------------------- lifecycle

  Future<void> newGame({required String name, required Role role}) async {
    final seed = DateTime.now().millisecondsSinceEpoch % 100000;
    state = GameEngine.newGame(
      playerName: name,
      playerRole: role,
      seed: seed,
      rng: Random(seed),
    );
    engine = GameEngine(state!, rng: Random(seed));
    step = GameStep.intro;
    final traitors = state!.traitors.map((t) => t.name).join(', ');
    engine!.addLog(
      LogKind.system,
      role == Role.traitor
          ? 'You are a Traitor. $traitors stand with you. Nobody else knows.'
          : 'You are a Faithful. Two Traitors are hiding among the ten.',
    );
    _resetRoundTable();
    await saveNow();
    notifyListeners();
  }

  Future<bool> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_saveKey);
    if (raw == null) return false;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final saved = GameState.fromJson(map['state'] as Map<String, dynamic>);
      state = saved;
      engine = GameEngine(saved, rng: Random(saved.seed + saved.day));
      step = GameStep.values.firstWhere(
        (s) => s.name == map['step'],
        orElse: () => GameStep.breakfast,
      );
      missionId = map['missionId'] as String?;
      roundTableIsFinale = map['roundTableIsFinale'] as bool? ?? false;
      inRunoff = false;
      runoffCandidates = [];
      playerVoted = false;
      aiVotesRunning = false;
      votesReady = false;
      revealedCount = 0;
      banishedToday = null;
      nightIsOver = false;
      if (step == GameStep.over) {
        step = GameStep.over;
      }
      notifyListeners();
      return true;
    } catch (_) {
      await prefs.remove(_saveKey);
      return false;
    }
  }

  Future<void> saveNow() async {
    final s = state;
    if (s == null) return;
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{
      'step': step.name,
      'state': s.toJson(),
      'missionId': missionId,
      'roundTableIsFinale': roundTableIsFinale,
      'savedAt': DateTime.now().toIso8601String(),
    };
    await prefs.setString(_saveKey, jsonEncode(data));
  }

  Future<void> clearSave() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saveKey);
  }

  Future<bool> hasSave() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_saveKey);
  }

  void _save() {
    unawaited(saveNow());
  }

  void _resetRoundTable() {
    tableVotes.clear();
    runoffVotes.clear();
    runoffCandidates = [];
    inRunoff = false;
    speechesDone = false;
    speechesRunning = false;
    playerVoted = false;
    aiVotesRunning = false;
    votesReady = false;
    revealedCount = 0;
    banishedToday = null;
    tieAtRandom = false;
    llmCallsThisTable = 0;
  }

  void _log(LogKind kind, String text,
      {Player? speaker, String? reason, String? targetId}) {
    engine?.addLog(kind, text,
        speaker: speaker, reason: reason, targetId: targetId);
    notifyListeners();
  }

  // ---------------------------------------------------------------- helpers

  List<Player> get alive => state?.alive ?? const [];

  List<Player> get aiAlive => alive.where((p) => !p.isPlayer).toList();

  Player? get player => state?.player;

  bool get playerIsTraitor => state?.player.role == Role.traitor;

  List<Player> get otherTraitors => alive
      .where((p) => p.role == Role.traitor && p.id != state?.playerId)
      .toList();

  Mission get mission {
    final id = missionId;
    if (id == null) return kMissions.first;
    return kMissions.firstWhere(
      (m) => m.id == id,
      orElse: () => kMissions.first,
    );
  }

  bool _llmAllowed() {
    if (!models.wantsLlm) return false;
    if (llmCallsThisTable >= 4) return false;
    if (_speechBudget.elapsed > const Duration(seconds: 45)) return false;
    return true;
  }

  Future<T> _aiLine<T>(Player speaker, Future<T> Function(AiBrain) call,
      {bool useLlm = true}) async {
    if (useLlm && _llmAllowed()) {
      llmCallsThisTable += 1;
      return call(llmBrain);
    }
    return call(fastBrain);
  }

  // -------------------------------------------------------------- day start

  Future<void> beginDay() async {
    final e = engine;
    final s = state;
    if (e == null || s == null) return;
    busy = true;
    status = 'The castle wakes up.';
    notifyListeners();

    final before = s.alive.length;
    e.startDay();
    missionId = _pickMission();
    s.missionIds = [...s.missionIds, missionId!];
    missionResult = null;
    shieldAnnounced = false;
    step = GameStep.breakfast;
    _resetRoundTable();
    status = null;
    busy = false;
    notifyListeners();
    _save();

    if (before != s.alive.length || s.lastShieldId != null) {
      await _breakfastReactions();
    }
  }

  String _pickMission() {
    final used = state?.missionIds ?? <String>[];
    final pool = kMissions.where((m) => !used.contains(m.id)).toList();
    final list = pool.isEmpty ? kMissions : pool;
    final pick = list[_rng.nextInt(list.length)];
    return pick.id;
  }

  Future<void> _breakfastReactions() async {
    final e = engine;
    final s = state;
    if (e == null || s == null) return;
    final victim = s.byId(s.lastMurderedId);
    final happened = s.lastMurderedId != null;
    final speakers = [...aiAlive]..shuffle(_rng);
    for (final p in speakers.take(3)) {
      if (!p.alive) continue;
      final line = await _aiLine(
        p,
        (b) => b.breakfastReaction(s, p,
            victim: victim, murderHappened: happened),
      );
      _log(LogKind.breakfast, line, speaker: p);
    }
  }

  Future<void> goToMission() async {
    step = GameStep.mission;
    _save();
    notifyListeners();
  }

  // ---------------------------------------------------------------- mission

  Future<void> chooseMissionOption(int index) async {
    final e = engine;
    final s = state;
    if (e == null || s == null) return;
    final m = mission;
    final option = m.options[index];
    final success = option.risk == 0 || _rng.nextDouble() > option.risk;

    String? shieldTo;
    if (option.shield) {
      if (option.label.toLowerCase().contains('give it')) {
        final others = aiAlive.toList()..shuffle(_rng);
        shieldTo = others.isEmpty ? s.playerId : others.first.id;
      } else {
        shieldTo = s.playerId;
      }
    }

    final gain = success ? option.pot : option.pot ~/ 2;
    final line = e.resolveMission(
      optionSource: m,
      option: option,
      success: success,
      shieldToId: shieldTo,
    );

    missionResult = MissionResult(
      title: m.title,
      success: success,
      gain: gain,
      line: line,
      shieldId: shieldTo,
      optionLabel: option.label,
    );
    _log(
      LogKind.mission,
      'You chose: ${option.label}.',
    );
    if (shieldTo == s.playerId) {
      _log(LogKind.mission,
          'You have a shield. You cannot be murdered tonight. It will not save you from a banishment.');
    } else if (shieldTo != null) {
      final p = s.byId(shieldTo);
      if (p != null) {
        _log(LogKind.mission, '${p.name} takes the shield. '
            'Nobody knows for certain who else has one.');
      }
    }
    notifyListeners();
    _save();
  }

  Future<void> announceShield() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    shieldAnnounced = true;
    s.player.shieldPublic = true;
    for (final p in s.alive) {
      if (p.id != s.playerId) e.addSuspicion(p.id, s.playerId, -0.04);
    }
    _log(LogKind.player,
        'You tell the group about your shield. Some of them believe you.');
    _save();
    notifyListeners();
  }

  Future<void> goToRoundTable({bool finale = false}) async {
    roundTableIsFinale = finale;
    step = GameStep.roundTable;
    _resetRoundTable();
    roundTableIsFinale = finale;
    _save();
    notifyListeners();
  }

  // ------------------------------------------------------------ round table

  Future<void> startSpeeches() async {
    final s = state;
    if (s == null || speechesRunning || speechesDone) return;
    speechesRunning = true;
    _speechBudget
      ..reset()
      ..start();
    notifyListeners();

    _log(LogKind.system,
        'The Round Table. Everyone takes a seat. The fire is low.');
    final speakers = [...aiAlive]..shuffle(_rng);
    for (final p in speakers) {
      if (!p.alive) continue;
      final line = await _aiLine(
        p,
        (b) => b.speech(s, p),
      );
      _log(LogKind.speech, line, speaker: p);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    _speechBudget.stop();
    speechesRunning = false;
    speechesDone = true;
    status = null;
    _log(LogKind.system, 'The table is open for your vote.');
    notifyListeners();
  }

  Future<void> submitPlayerVote(String targetId, String reason) async {
    final s = state;
    if (s == null) return;
    final text = reason.trim().isEmpty ? 'No reason given.' : reason.trim();
    tableVotes.add(VoteRecord(s.playerId, targetId, text));
    playerVoted = true;
    final target = s.byId(targetId);
    _log(LogKind.vote, 'I vote for ${target?.name ?? 'nobody'}. $text',
        speaker: s.player);
    notifyListeners();
    _save();
  }

  Future<void> collectAiVotes() async {
    final s = state;
    if (s == null || aiVotesRunning || votesReady) return;
    aiVotesRunning = true;
    notifyListeners();
    final voters = [...aiAlive]..shuffle(_rng);
    for (final p in voters) {
      if (!p.alive) continue;
      final v = await _aiLine(p, (b) => b.vote(s, p));
      tableVotes.add(VoteRecord(p.id, v.targetId, v.reason));
      notifyListeners();
    }
    aiVotesRunning = false;
    votesReady = true;
    _log(LogKind.system, 'Every vote is in. Reveal them one by one.');
    notifyListeners();
    _save();
  }

  /// Votes in a stable order for the reveal.
  List<VoteRecord> get orderedVotes {
    final s = state;
    if (s == null) return tableVotes;
    final order = <VoteRecord>[];
    final playerVote = tableVotes.where((v) => v.voterId == s.playerId).toList();
    final aiVotes = tableVotes.where((v) => v.voterId != s.playerId).toList();
    if (playerVote.isNotEmpty) order.add(playerVote.first);
    order.addAll(aiVotes);
    return order;
  }

  Future<void> revealNextVote() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    final votes = orderedVotes;
    if (revealedCount >= votes.length) {
      await _resolveTable();
      return;
    }
    final v = votes[revealedCount];
    final voter = s.byId(v.voterId);
    final target = s.byId(v.targetId);
    revealedCount += 1;
    if (voter != null) {
      _log(LogKind.vote,
          '${voter.firstName} votes for ${target?.firstName ?? '?'}. ${v.reason}',
          speaker: voter, targetId: v.targetId, reason: v.reason);
    }
    if (voter != null && target != null) {
      e.addSuspicion(voter.id, target.id, 0.12);
    }
    if (revealedCount >= votes.length) {
      await _resolveTable();
      return;
    }
    notifyListeners();
  }

  Future<void> _resolveTable() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;

    if (inRunoff) {
      final plan = e.planRunOff(runoffCandidates, runoffVotes);
      tieAtRandom = plan.pickedAtRandom;
      if (plan.pickedAtRandom) {
        _log(LogKind.system,
            'The run-off is tied again. The group must pick at random.');
      }
      await _doBanish(plan.targetId);
      return;
    }

    final plan = e.planBanish(tableVotes);
    if (plan.needsRunOff) {
      inRunoff = true;
      runoffCandidates = plan.tied;
      runoffVotes.clear();
      playerVoted = false;
      votesReady = false;
      revealedCount = 0;
      final names = plan.tied
          .map((id) => s.byId(id)?.firstName ?? '?')
          .join(' and ');
      _log(LogKind.system,
          'It is a tie between $names. A run-off vote. Those tied cannot vote.');
      notifyListeners();
      _save();
      return;
    }
    await _doBanish(plan.targetId);
  }

  Future<void> _doBanish(String? id) async {
    final s = state;
    final e = engine;
    if (s == null || e == null || id == null) return;

    s.lastVotes = [...tableVotes];
    final banished = e.banish(id);
    banishedToday = banished;

    // The group reacts to the reveal.
    for (final p in aiAlive.take(2)) {
      if (!p.alive) continue;
      if (banished.role == Role.traitor) {
        e.addSuspicion(p.id, s.playerId, 0.0);
      }
    }
    if (banished.role == Role.traitor) {
      _log(LogKind.banish,
          'A Traitor is gone. The room is loud. Some faces are too still.');
      // Traitors who voted with the room look cleaner.
      for (final p in s.alive) {
        if (p.role == Role.traitor) {
          e.addSuspicionFromAll(p.id, -0.08);
        }
      }
    } else {
      _log(LogKind.banish,
          'A Faithful is gone. The Traitors have one more night.');
      for (final v in tableVotes) {
        if (v.targetId == banished.id) {
          e.addSuspicionFromAll(v.voterId, 0.1);
        }
      }
    }
    notifyListeners();
    _save();
  }

  Future<void> submitRunoffVote(String targetId, String reason) async {
    final s = state;
    if (s == null) return;
    runoffVotes.add(VoteRecord(
      s.playerId,
      targetId,
      reason.trim().isEmpty ? 'I have to choose.' : reason.trim(),
    ));
    playerVoted = true;
    notifyListeners();
    await collectRunoffAiVotes();
  }

  Future<void> collectRunoffAiVotes() async {
    final s = state;
    if (s == null) return;
    aiVotesRunning = true;
    notifyListeners();
    final voters = aiAlive.where((p) => !runoffCandidates.contains(p.id));
    for (final p in voters) {
      final choice = runoffCandidates[_rng.nextInt(runoffCandidates.length)];
      final target = s.byId(choice);
      runoffVotes.add(VoteRecord(
        p.id,
        choice,
        'I have to pick one of them. ${target?.firstName ?? 'They'} worries me more.',
      ));
      notifyListeners();
    }
    aiVotesRunning = false;
    votesReady = true;
    revealedCount = 0;
    _log(LogKind.system, 'The run-off votes are in.');
    notifyListeners();
  }

  List<VoteRecord> get orderedRunoffVotes {
    final s = state;
    if (s == null) return runoffVotes;
    final mine = runoffVotes.where((v) => v.voterId == s.playerId).toList();
    final rest = runoffVotes.where((v) => v.voterId != s.playerId).toList();
    return [...mine, ...rest];
  }

  Future<void> revealNextRunoffVote() async {
    final s = state;
    if (s == null) return;
    final votes = orderedRunoffVotes;
    if (revealedCount >= votes.length) {
      await _resolveTable();
      return;
    }
    final v = votes[revealedCount];
    final voter = s.byId(v.voterId);
    final target = s.byId(v.targetId);
    revealedCount += 1;
    _log(LogKind.vote,
        '${voter?.firstName ?? '?'} votes for ${target?.firstName ?? '?'}. ${v.reason}',
        speaker: voter, targetId: v.targetId, reason: v.reason);
    if (revealedCount >= votes.length) {
      await _resolveTable();
      return;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ night

  Future<void> goToNight() async {
    step = GameStep.night;
    nightIsOver = false;
    nightLine = null;
    recruitOfferPending = false;
    _save();
    notifyListeners();
  }

  /// The player is a Traitor: the other Traitor speaks first.
  Future<void> traitorTalk() async {
    final s = state;
    if (s == null || nightTalkRunning) return;
    nightTalkRunning = true;
    notifyListeners();
    final partners = otherTraitors;
    if (partners.isNotEmpty) {
      final partner = partners.first;
      final line = await _aiLine(
        partner,
        (b) => b.murderTalk(s, partner, s.traitors),
      );
      nightLine = line;
      _log(LogKind.night, line, speaker: partner);
    }
    nightTalkRunning = false;
    notifyListeners();
  }

  Future<void> chooseMurder(String targetId) async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    e.chooseMurder(targetId);
    final target = s.byId(targetId);
    // The player knows the truth; the others learn it at breakfast.
    _log(LogKind.night,
        'You choose ${target?.name ?? '?'}. The letter is sealed. '
        'Nobody in the castle will know until breakfast.');
    nightIsOver = true;
    notifyListeners();
    _save();
  }

  Future<void> chooseRecruit(String targetId) async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    e.recruit(targetId);
    nightIsOver = true;
    notifyListeners();
    _save();
  }

  /// The player is a Faithful. The Traitors act without him.
  Future<void> runAiNight() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    busy = true;
    notifyListeners();

    final traitors = s.traitors;
    if (traitors.isEmpty) {
      nightIsOver = true;
      busy = false;
      notifyListeners();
      return;
    }

    // Recruitment first: one Traitor, and the numbers allow it.
    if (e.canRecruit && s.player.alive) {
      final wantPlayer = _rng.nextDouble() < 0.45;
      if (wantPlayer) {
        recruitOfferPending = true;
        recruitUltimatum = s.faithful.length <= 5;
        busy = false;
        notifyListeners();
        return;
      }
      final candidates = s.faithful.where((p) => !p.isPlayer).toList();
      if (candidates.isNotEmpty) {
        candidates.sort((a, b) => _rng.nextDouble().compareTo(_rng.nextDouble()));
        e.recruit(candidates.first.id);
        _log(LogKind.night,
            'A letter slides under a door in the night. Someone has been offered a cloak.');
        nightIsOver = true;
        busy = false;
        notifyListeners();
        _save();
        return;
      }
    }

    // Murder: pick a Faithful who is well trusted.
    final targets = s.faithful.where((p) => !p.isPlayer).toList();
    final pool = targets.isNotEmpty ? targets : s.faithful;
    if (pool.isEmpty) {
      nightIsOver = true;
      busy = false;
      notifyListeners();
      return;
    }
    pool.sort((a, b) {
      final ta = s.traitors.fold<double>(
          0, (sum, t) => sum + (1 - e.suspicionOf(t.id, a.id)));
      final tb = s.traitors.fold<double>(
          0, (sum, t) => sum + (1 - e.suspicionOf(t.id, b.id)));
      return tb.compareTo(ta);
    });
    final victim = pool.first;
    e.chooseMurder(victim.id);
    _log(LogKind.night,
        'You sleep badly. Somewhere above you, a door closes. ');
    nightIsOver = true;
    busy = false;
    notifyListeners();
    _save();
  }

  Future<void> answerRecruitOffer(bool accept) async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    recruitOfferPending = false;
    if (accept || recruitUltimatum) {
      final wasUltimatum = recruitUltimatum;
      e.recruit(s.playerId);
      _log(LogKind.recruit,
          'You take the cloak. You are a Traitor now.'
          '${wasUltimatum ? ' There was never a choice.' : ''}');
    } else {
      _log(LogKind.recruit,
          'You refuse the offer. The letter burns in the fire. You stay a Faithful.');
      // The Traitors murder instead.
      final targets = s.faithful.where((p) => !p.isPlayer).toList();
      if (targets.isNotEmpty) {
        targets.shuffle(_rng);
        e.chooseMurder(targets.first.id);
      }
    }
    recruitUltimatum = false;
    nightIsOver = true;
    notifyListeners();
    _save();
  }

  // -------------------------------------------------------------- after night

  /// Moves from night into the next morning, the finale, or the result.
  Future<void> continueAfterNight() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;

    final win = e.winnerSide;
    if (win != null) {
      await _finish(win);
      return;
    }
    if (s.alive.length <= GameEngine.endgameThreshold) {
      await startFinale();
      return;
    }
    await beginDay();
  }

  // ---------------------------------------------------------------- finale

  Future<void> startFinale() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    step = GameStep.finale;
    finaleChoices.clear();
    finaleRevealed = 0;
    finaleVoteOpen = true;
    playerFinaleChoice = null;
    _log(LogKind.finale,
        'The final fire. ${s.alive.length} players are left. '
        'The group can banish again, or end the game. '
        'If one Traitor is still here at the end, the Traitors take the pot.');
    _save();
    notifyListeners();
  }

  Future<void> castFinaleVote(bool banishAgain) async {
    final s = state;
    final e = engine;
    if (s == null || e == null || !finaleVoteOpen) return;
    playerFinaleChoice = banishAgain;
    finaleChoices[s.playerId] = banishAgain;
    finaleRevealed = 1;
    _log(
      LogKind.finale,
      banishAgain
          ? 'You vote to banish again.'
          : 'You vote to end the game.',
      speaker: s.player,
    );
    notifyListeners();
  }

  Future<void> revealNextFinaleVote() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    if (finaleVoteOpen) {
      // Ask every AI player once, then reveal them one by one.
      for (final p in aiAlive) {
        if (finaleChoices.containsKey(p.id)) continue;
        final choice = await _aiLine(
          p,
          (b) => b.wantsBanishAgain(s, p),
          useLlm: true,
        );
        finaleChoices[p.id] = choice;
        notifyListeners();
      }
      finaleVoteOpen = false;
      finaleRevealed = 0;
      _log(LogKind.finale, 'The votes are in.');
      notifyListeners();
      return;
    }

    if (finaleRevealed < finaleChoices.length) {
      final id = finaleChoices.keys.elementAt(finaleRevealed);
      finaleRevealed += 1;
      final p = s.byId(id);
      final again = finaleChoices[id] ?? false;
      _log(LogKind.finale,
          '${p?.firstName ?? '?'} votes to ${again ? 'banish again' : 'end the game'}.');
      notifyListeners();
      if (finaleRevealed >= finaleChoices.length) {
        await _resolveFinaleVote();
      }
      return;
    }
  }

  Future<void> _resolveFinaleVote() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    final again = finaleChoices.values.where((v) => v).length;
    final end = finaleChoices.values.where((v) => !v).length;
    if (again > end && s.alive.length > 2) {
      _log(LogKind.finale,
          'The group votes to banish again. One more Round Table.');
      await goToRoundTable(finale: true);
      return;
    }
    await _endGame();
  }

  Future<void> _endGame() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    final traitorsLeft = s.traitors;
    e.endGame(traitorsLeft: traitorsLeft.isNotEmpty);
    step = GameStep.over;
    if (traitorsLeft.isEmpty) {
      _log(LogKind.finale,
          'No Traitors are left. The Faithful share the pot.');
    } else {
      final names = traitorsLeft.map((t) => t.name).join(' and ');
      _log(LogKind.finale, '$names takes the pot. The Traitors win.');
    }
    await saveNow();
    notifyListeners();
  }

  /// Called after a finale round-table banishment.
  Future<void> afterFinaleBanish() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    final win = e.winnerSide;
    if (win != null) {
      await _finish(win);
      return;
    }
    if (s.alive.length <= 2) {
      await _endGame();
      return;
    }
    await startFinale();
  }

  /// Called after a normal round table, when the player taps Continue.
  Future<void> afterBanishment() async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    final win = e.winnerSide;
    if (win != null) {
      await _finish(win);
      return;
    }
    if (roundTableIsFinale) {
      await afterFinaleBanish();
      return;
    }
    if (s.alive.length <= GameEngine.endgameThreshold) {
      await startFinale();
      return;
    }
    await goToNight();
  }

  Future<void> _finish(WinSide side) async {
    final s = state;
    final e = engine;
    if (s == null || e == null) return;
    e.endGame(traitorsLeft: side == WinSide.traitor);
    step = GameStep.over;
    await saveNow();
    notifyListeners();
  }

  bool get playerWon {
    final s = state;
    if (s == null || s.winnerSide == null) return false;
    final side = s.winnerSide == Role.traitor ? WinSide.traitor : WinSide.faithful;
    final mine = s.player.role == Role.traitor ? WinSide.traitor : WinSide.faithful;
    return side == mine;
  }

  String get aiStatusLine {
    if (!models.wantsLlm) return 'Fast brain (built in)';
    if (llmBrain.llmCalls == 0) return 'On-device model, warming up';
    return llmBrain.label;
  }
}
