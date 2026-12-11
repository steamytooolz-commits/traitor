import 'dart:math';

import '../models/log_entry.dart';
import '../models/mission.dart';
import '../models/player.dart';

/// Where the run is right now.
enum Phase {
  breakfast,
  mission,
  discussion,
  roundTable,
  night,
  finale,
  over,
}

class VoteRecord {
  VoteRecord(this.voterId, this.targetId, this.reason);

  final String voterId;
  final String targetId;
  final String reason;

  Map<String, dynamic> toJson() =>
      {'voterId': voterId, 'targetId': targetId, 'reason': reason};

  factory VoteRecord.fromJson(Map<String, dynamic> json) => VoteRecord(
        json['voterId'] as String,
        json['targetId'] as String,
        json['reason'] as String? ?? '',
      );
}

class GameState {
  GameState({
    required this.seed,
    required this.playerId,
    required this.players,
    this.version = 1,
    this.day = 0,
    this.phase = Phase.breakfast,
    this.pot = 0,
    this.log = const [],
    Map<String, Map<String, double>>? suspicion,
    this.pendingMurderId,
    this.pendingShieldHolderId,
    this.lastRecruitDay,
    this.finaleBanishCount = 0,
    this.gameEnded = false,
    this.winnerSide,
    this.missionIds = const [],
    this.lastVotes = const [],
    this.lastBanishedId,
    this.lastMurderedId,
    this.lastShieldId,
  }) : suspicion = suspicion ??
            {for (final p in players) p.id: <String, double>{}};

  int version;
  int seed;
  int day;
  Phase phase;
  int pot;
  final String playerId;
  final List<Player> players;
  List<LogEntry> log;
  final Map<String, Map<String, double>> suspicion;

  /// Chosen at night, applied at breakfast of the next day.
  String? pendingMurderId;

  /// Set when a murder is blocked, so the morning can explain it.
  String? pendingShieldHolderId;
  int? lastRecruitDay;
  int finaleBanishCount;
  bool gameEnded;
  Role? winnerSide;
  List<String> missionIds;

  /// Public facts from the last Round Table and night, used by the AI.
  List<VoteRecord> lastVotes;
  String? lastBanishedId;
  String? lastMurderedId;
  String? lastShieldId;

  Player get player => players.firstWhere((p) => p.id == playerId);

  List<Player> get alive => players.where((p) => p.alive).toList();

  List<Player> get dead => players.where((p) => !p.alive).toList();

  List<Player> get traitors =>
      players.where((p) => p.role == Role.traitor && p.alive).toList();

  List<Player> get faithful =>
      players.where((p) => p.role == Role.faithful && p.alive).toList();

  Player? byId(String? id) {
    if (id == null) return null;
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  Player? byName(String name) {
    final needle = name.trim().toLowerCase();
    for (final p in players) {
      if (p.name.toLowerCase() == needle ||
          p.firstName.toLowerCase() == needle) {
        return p;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'seed': seed,
        'day': day,
        'phase': phase.name,
        'pot': pot,
        'playerId': playerId,
        'players': players.map((p) => p.toJson()).toList(),
        'log': log.map((e) => e.toJson()).toList(),
        'suspicion': suspicion,
        if (pendingMurderId != null) 'pendingMurderId': pendingMurderId,
        if (pendingShieldHolderId != null)
          'pendingShieldHolderId': pendingShieldHolderId,
        if (lastRecruitDay != null) 'lastRecruitDay': lastRecruitDay,
        'finaleBanishCount': finaleBanishCount,
        'gameEnded': gameEnded,
        if (winnerSide != null) 'winnerSide': winnerSide!.name,
        'missionIds': missionIds,
        'lastVotes': lastVotes.map((v) => v.toJson()).toList(),
        if (lastBanishedId != null) 'lastBanishedId': lastBanishedId,
        if (lastMurderedId != null) 'lastMurderedId': lastMurderedId,
        if (lastShieldId != null) 'lastShieldId': lastShieldId,
      };

  factory GameState.fromJson(Map<String, dynamic> json) {
    final players = (json['players'] as List)
        .map((e) => Player.fromJson(e as Map<String, dynamic>))
        .toList();
    final rawSuspicion = json['suspicion'] as Map<String, dynamic>?;
    final suspicion = <String, Map<String, double>>{
      for (final p in players) p.id: <String, double>{},
    };
    if (rawSuspicion != null) {
      rawSuspicion.forEach((from, targets) {
        final map = <String, double>{};
        (targets as Map<String, dynamic>).forEach((to, value) {
          map[to] = (value as num).toDouble();
        });
        suspicion[from] = map;
      });
    }
    return GameState(
      version: json['version'] as int? ?? 1,
      seed: json['seed'] as int? ?? 0,
      day: json['day'] as int? ?? 0,
      phase: Phase.values.firstWhere(
        (p) => p.name == json['phase'],
        orElse: () => Phase.breakfast,
      ),
      pot: json['pot'] as int? ?? 0,
      playerId: json['playerId'] as String,
      players: players,
      log: (json['log'] as List? ?? [])
          .map((e) => LogEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      suspicion: suspicion,
      pendingMurderId: json['pendingMurderId'] as String?,
      pendingShieldHolderId: json['pendingShieldHolderId'] as String?,
      lastRecruitDay: json['lastRecruitDay'] as int?,
      finaleBanishCount: json['finaleBanishCount'] as int? ?? 0,
      gameEnded: json['gameEnded'] as bool? ?? false,
      winnerSide: json['winnerSide'] == null
          ? null
          : Role.values.firstWhere(
              (r) => r.name == json['winnerSide'],
              orElse: () => Role.faithful,
            ),
      missionIds: (json['missionIds'] as List? ?? []).cast<String>(),
      lastVotes: (json['lastVotes'] as List? ?? [])
          .map((e) => VoteRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastBanishedId: json['lastBanishedId'] as String?,
      lastMurderedId: json['lastMurderedId'] as String?,
      lastShieldId: json['lastShieldId'] as String?,
    );
  }
}

/// The count of a vote round.
class Tally {
  Tally(this.counts, this.top, this.tied);

  final Map<String, int> counts;
  final List<String> top;
  final bool tied;

  int countFor(String id) => counts[id] ?? 0;
}

/// The result of one vote round or a run-off.
class BanishPlan {
  const BanishPlan({
    required this.tally,
    this.targetId,
    required this.needsRunOff,
    this.tied = const [],
    this.pickedAtRandom = false,
  });

  final Tally tally;
  final String? targetId;
  final bool needsRunOff;
  final List<String> tied;
  final bool pickedAtRandom;
}

enum WinSide { faithful, traitor }

/// The rules of the game, as pure logic with no UI and no I/O.
class GameEngine {
  GameEngine(this.state, {Random? rng}) : rng = rng ?? Random(state.seed);

  final GameState state;
  final Random rng;

  static const int castSize = 10;
  static const int defaultTraitorCount = 2;
  static const int endgameThreshold = 4;

  /// Makes a fresh run. The player chooses a name and a side.
  /// Traitor: the player plus one AI Traitor (8 AI Faithful).
  /// Faithful: two AI Traitors (7 AI Faithful).
  static GameState newGame({
    required String playerName,
    required Role playerRole,
    int seed = 0,
    Random? rng,
    List<Player>? aiPlayers,
  }) {
    final random = rng ?? Random(seed);
    final trimmed = playerName.trim().isEmpty ? 'You' : playerName.trim();
    final player = Player(
      id: 'p0',
      name: trimmed,
      age: 0,
      job: 'The player',
      personality: 'You.',
      voice: 'you',
      colorIndex: 9,
      isPlayer: true,
      role: playerRole,
      suspicionSeed: 0.2,
    );
    final ais = aiPlayers ?? buildAiPlayers(rng: random);
    final players = [player, ...ais];

    final aiTraitorsWanted =
        playerRole == Role.traitor ? 1 : defaultTraitorCount;
    final shuffled = [...ais]..shuffle(random);
    for (var i = 0; i < aiTraitorsWanted && i < shuffled.length; i++) {
      shuffled[i].role = Role.traitor;
    }

    final suspicion = <String, Map<String, double>>{};
    for (final from in players) {
      suspicion[from.id] = {};
      for (final to in players) {
        if (from.id == to.id) continue;
        suspicion[from.id]![to.id] =
            (0.1 + random.nextDouble() * 0.45).clamp(0.0, 1.0);
      }
    }

    final state = GameState(
      seed: seed,
      playerId: player.id,
      players: players,
      suspicion: suspicion,
    );
    final engine = GameEngine(state, rng: random);
    engine.addLog(
      LogKind.system,
      'Ten people arrive at the castle. They walk in as Faithful. '
      'Before the first night, a few of them will be chosen as Traitors.',
    );
    return state;
  }

  // ---------------------------------------------------------------- getters

  List<Player> get alive => state.alive;
  int get aliveCount => state.alive.length;
  int get traitorCount => state.traitors.length;
  int get faithfulCount => state.faithful.length;
  Player get player => state.player;
  bool get playerIsTraitor => state.player.role == Role.traitor;

  List<Player> get aliveTraitors => state.traitors;

  bool get inEndgame => aliveCount <= endgameThreshold;

  /// The Traitors may recruit only when one Traitor is left.
  bool get canRecruit =>
      traitorCount == 1 &&
      faithfulCount >= 4 &&
      (state.lastRecruitDay == null || state.day - state.lastRecruitDay! >= 1);

  WinSide? get winnerSide {
    if (state.gameEnded) {
      return state.winnerSide == Role.traitor ? WinSide.traitor : WinSide.faithful;
    }
    if (traitorCount == 0) return WinSide.faithful;
    if (faithfulCount == 0) return WinSide.traitor;
    return null;
  }

  // ------------------------------------------------------------------- log

  void addLog(
    LogKind kind,
    String text, {
    Player? speaker,
    String? reason,
    String? targetId,
  }) {
    state.log = [
      ...state.log,
      LogEntry(
        kind: kind,
        text: text,
        speakerId: speaker?.id,
        speakerName: speaker?.name,
        day: state.day,
        reason: reason,
        targetId: targetId,
      ),
    ];
  }

  // ------------------------------------------------------------- suspicion

  double suspicionOf(String fromId, String toId) =>
      state.suspicion[fromId]?[toId] ?? 0.3;

  void addSuspicion(String fromId, String toId, double delta) {
    if (fromId == toId) return;
    final map = state.suspicion[fromId];
    if (map == null) return;
    map[toId] = ((map[toId] ?? 0.3) + delta).clamp(0.0, 1.0);
  }

  void addSuspicionFromAll(String toId, double delta, {String? exceptId}) {
    for (final p in alive) {
      if (p.id == toId || p.id == exceptId) continue;
      addSuspicion(p.id, toId, delta);
    }
  }

  /// Who does [fromId] distrust most? Ties are broken at random.
  List<Player> rankedSuspicion(String fromId, {bool excludeTraitors = false}) {
    final list = alive.where((p) => p.id != fromId).toList();
    if (excludeTraitors) {
      list.removeWhere((p) => p.role == Role.traitor);
    }
    list.sort((a, b) => suspicionOf(fromId, b.id)
        .compareTo(suspicionOf(fromId, a.id)));
    return list;
  }

  // ------------------------------------------------------------------ turns

  /// Starts a new day. A murder from the night before is found at breakfast.
  void startDay() {
    state.day += 1;
    state.phase = Phase.breakfast;
    addLog(LogKind.morning, 'Day ${state.day}. The castle wakes up.');
    _resolvePendingMurder();
  }

  void _resolvePendingMurder() {
    final victim = state.byId(state.pendingMurderId);
    state.pendingMurderId = null;
    if (victim == null || !victim.alive) {
      // No murder to resolve. A shield won earlier today must survive until
      // the night it protects, so only expire shields from day two onwards.
      if (state.day > 1) _clearShields();
      return;
    }
    if (victim.hasShield) {
      victim.hasShield = false;
      victim.shieldPublic = true;
      addLog(
        LogKind.breakfast,
        '${victim.name} did not come down for breakfast at first. '
        'Then the door opened and ${victim.firstName} walked in. '
        'The shield worked. Nobody was murdered last night.',
      );
      state.pendingShieldHolderId = victim.id;
      state.lastShieldId = victim.id;
      _clearShields();
      addSuspicionFromAll(victim.id, 0.05);
      return;
    }
    victim
      ..alive = false
      ..exit = ExitKind.murdered
      ..exitDay = state.day
      ..revealedRole = victim.role;
    state.lastMurderedId = victim.id;
    addLog(
      LogKind.breakfast,
      '${victim.name} does not come to breakfast. '
      'The others find the letter in the hall. '
      '${victim.name} was murdered in the night. No goodbye.',
    );
    for (final p in alive) {
      addSuspicion(p.id, victim.id, -0.2);
    }
    _clearShields();
  }

  void _clearShields() {
    for (final p in state.players) {
      p.hasShield = false;
    }
  }

  /// Resolves today's mission. The controller decides success from the risk.
  String resolveMission({
    required Mission optionSource,
    required MissionOption option,
    required bool success,
    required String? shieldToId,
  }) {
    final gain = success ? option.pot : option.pot ~/ 2;
    state.pot += gain;
    if (option.shield && shieldToId != null) {
      final target = state.byId(shieldToId);
      if (target != null && target.alive) {
        target.hasShield = true;
        state.lastShieldId = target.id;
      }
    }
    final line = success ? optionSource.successLine : optionSource.failLine;
    addLog(
      LogKind.mission,
      '$line The pot is now £${state.pot}.',
    );
    state.phase = Phase.discussion;
    return line;
  }

  Map<String, dynamic> toJson() => state.toJson();

  // ------------------------------------------------------------------ votes

  Tally tallyVotes(List<VoteRecord> votes) {
    final counts = <String, int>{};
    for (final v in votes) {
      counts[v.targetId] = (counts[v.targetId] ?? 0) + 1;
    }
    var best = 0;
    for (final c in counts.values) {
      if (c > best) best = c;
    }
    final top = counts.entries
        .where((e) => e.value == best && best > 0)
        .map((e) => e.key)
        .toList();
    return Tally(counts, top, top.length > 1);
  }

  /// First round. A tie needs a run-off between the tied players.
  BanishPlan planBanish(List<VoteRecord> votes) {
    final t = tallyVotes(votes);
    if (t.top.isEmpty) {
      return BanishPlan(tally: t, needsRunOff: false);
    }
    if (t.tied) {
      return BanishPlan(tally: t, needsRunOff: true, tied: t.top);
    }
    return BanishPlan(tally: t, targetId: t.top.first, needsRunOff: false);
  }

  /// Run-off vote. A second tie is broken at random, on camera.
  BanishPlan planRunOff(List<String> tied, List<VoteRecord> runoffVotes) {
    final allowed = tied.toSet();
    final filtered =
        runoffVotes.where((v) => allowed.contains(v.targetId)).toList();
    final t = tallyVotes(filtered);
    if (t.top.length == 1) {
      return BanishPlan(tally: t, targetId: t.top.first, needsRunOff: false);
    }
    final pick = tied[rng.nextInt(tied.length)];
    return BanishPlan(
      tally: t,
      targetId: pick,
      needsRunOff: false,
      tied: tied,
      pickedAtRandom: true,
    );
  }

  /// Removes a player at the Round Table. Their side is revealed.
  Player banish(String id) {
    final target = state.byId(id);
    if (target == null || !target.alive) {
      throw StateError('Cannot banish $id: not in the game');
    }
    target
      ..alive = false
      ..exit = ExitKind.banished
      ..exitDay = state.day
      ..revealedRole = target.role;
    state.lastBanishedId = target.id;
    addLog(
      LogKind.banish,
      '${target.name} is banished. Everyone looks at the seat. '
      '${target.name} was a ${target.role.label}.',
    );
    state.phase = Phase.night;
    return target;
  }

  // ------------------------------------------------------------------- night

  /// Traitors agree on a victim. The murder resolves at breakfast.
  void chooseMurder(String id) {
    final target = state.byId(id);
    if (target == null || !target.alive) {
      throw StateError('Cannot murder $id: not in the game');
    }
    state.pendingMurderId = id;
    state.phase = Phase.night;
  }

  /// Converts a Faithful into a Traitor.
  void recruit(String id) {
    final target = state.byId(id);
    if (target == null || !target.alive) {
      throw StateError('Cannot recruit $id: not in the game');
    }
    if (target.role == Role.traitor) {
      throw StateError('$id is already a Traitor');
    }
    target
      ..role = Role.traitor
      ..recruited = true;
    state.lastRecruitDay = state.day;
    addLog(
      LogKind.recruit,
      'One Traitor is left. In the tower, the Traitors send a letter. '
      '${target.name} is offered a place among the Traitors.',
    );
  }

  /// Ends the game. Called by the finale when the group ends it.
  void endGame({required bool traitorsLeft}) {
    state.gameEnded = true;
    state.phase = Phase.over;
    state.winnerSide = traitorsLeft ? Role.traitor : Role.faithful;
  }

  void touchFinale() {
    state.finaleBanishCount += 1;
  }
}
