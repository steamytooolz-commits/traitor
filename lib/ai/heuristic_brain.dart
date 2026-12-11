import 'dart:math';

import '../engine/game_engine.dart';
import '../models/player.dart';
import 'brain.dart';

/// The built-in brain. It needs no model, and it plays to win:
/// Traitors deflect and lie, Faithfuls build cases, and everyone
/// defends their own name when the table turns on them.
class HeuristicBrain implements AiBrain {
  HeuristicBrain({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;

  // ------------------------------------------------------------ utilities

  String _pick(List<String> options) => options[_rng.nextInt(options.length)];

  int _style(String name) {
    var sum = 0;
    for (final unit in name.codeUnits) {
      sum += unit;
    }
    return sum % 3;
  }

  String _opener(Player p) {
    switch (_style(p.name)) {
      case 0:
        return _pick(['I don\'t like saying this, but', 'I have watched everyone today, and']);
      case 1:
        return _pick(['I will be straight with you.', 'No point dancing about it.']);
      default:
        return _pick(['There is a thing that does not add up.', 'I have a small list in my head.']);
    }
  }

  List<Player> _others(GameState s, Player speaker) =>
      s.alive.where((p) => p.id != speaker.id).toList();

  double _groupSuspicion(GameState s, Player target) {
    final voters = s.alive.where((p) => p.id != target.id).toList();
    if (voters.isEmpty) return 0.3;
    var total = 0.0;
    for (final v in voters) {
      total += s.suspicion[v.id]?[target.id] ?? 0.3;
    }
    return total / voters.length;
  }

  bool _votedForMe(GameState s, Player target, Player speaker) {
    for (final v in s.lastVotes) {
      if (v.voterId == target.id && v.targetId == speaker.id) return true;
    }
    return false;
  }

  bool _accusedMe(GameState s, Player target, Player speaker) {
    final needle = '${target.name} ';
    for (final entry in s.log.reversed.take(24)) {
      if (entry.speakerId == target.id &&
          entry.text.toLowerCase().contains(speaker.firstName.toLowerCase())) {
        return true;
      }
      if (entry.text.startsWith(needle)) return true;
    }
    return false;
  }

  /// Score for "this person is suspicious". Higher is more suspicious.
  double _suspicionScore(GameState s, Player speaker, Player target) {
    var score = (s.suspicion[speaker.id]?[target.id] ?? 0.3) * 2.0;
    score += _groupSuspicion(s, target) * 0.8;
    if (_votedForMe(s, target, speaker)) score += 0.55;
    if (_accusedMe(s, target, speaker)) score += 0.35;
    if (target.hasShield || target.shieldPublic) score += 0.15;
    score += _rng.nextDouble() * 0.45;
    return score;
  }

  Player? _coTraitor(GameState s, Player speaker) {
    if (speaker.role != Role.traitor) return null;
    for (final p in s.alive) {
      if (p.id != speaker.id && p.role == Role.traitor) return p;
    }
    return null;
  }

  // ---------------------------------------------------------------- speech

  @override
  Future<String> speech(GameState state, Player speaker) async {
    final s = state;
    final others = _others(s, speaker);
    if (others.isEmpty) return 'There is no one left to accuse.';

    final isTraitor = speaker.role == Role.traitor;
    final partner = _coTraitor(s, speaker);
    final myHeat = _groupSuspicion(s, speaker);
    final coHeat = partner == null ? 0.0 : _groupSuspicion(s, partner);
    final defending = myHeat > 0.5 || _rng.nextDouble() < 0.35;

    // Pick who to name.
    Player? accuse;
    if (isTraitor) {
      final faithful = others.where((p) => p.role == Role.faithful).toList();
      final pool = faithful.isEmpty ? others : faithful;
      // A Traitor throws the group at a Faithful who is already warm.
      pool.sort((a, b) =>
          _groupSuspicion(s, b).compareTo(_groupSuspicion(s, a)));
      accuse = pool[_rng.nextInt(pool.length.clamp(1, 3))];
      // If the partner is in real danger, defend them loudly instead.
      if (partner != null && coHeat > 0.55 && _rng.nextDouble() < 0.6) {
        accuse = null;
      }
    } else {
      // Faithful: follow their own suspicion, with a little doubt.
      final ranked = [...others]
        ..sort((a, b) => _suspicionScore(s, speaker, b)
            .compareTo(_suspicionScore(s, speaker, a)));
      if (ranked.isNotEmpty) {
        accuse = ranked[_rng.nextInt(ranked.length.clamp(1, 2))];
      }
    }

    final parts = <String>[];

    if (defending) {
      parts.add(_pick([
        'My name is in the room tonight, so let me answer that first.',
        'I know people are looking at me. That is fair. Look properly.',
        'Before anyone says my name, hear me.',
        'I have nothing to hide, and I will say that to anyone.',
      ]));
      parts.add(_pick([
        'I am a Faithful. If I go tonight, the Traitors get a free night.',
        'Every vote I have given was my own, and I said why at the table.',
        'I have been wrong about people. Being wrong is not the same as being dark.',
        'Look at what I did, not at how I said it.',
      ]));
    }

    if (partner != null && coHeat > 0.55 && _rng.nextDouble() < 0.65) {
      parts.add(_pick([
        '${partner.firstName} is loud, and loud reads as guilty. I do not buy it.',
        'The case on ${partner.firstName} is built on nerves, not facts.',
        'I sat next to ${partner.firstName} in that mission. That was not a Traitor at work.',
        'If ${partner.firstName} goes, we lose a Faithful and we learn nothing.',
      ]));
    } else if (accuse != null) {
      final reasons = <String>[
        '${accuse.firstName} was very quiet after the mission.',
        '${accuse.firstName} gave a reason for that vote that did not hold up.',
        '${accuse.firstName} never comes to the table with a name first.',
        '${accuse.firstName} took the shield and told nobody.',
        '${accuse.firstName} keeps agreeing with whoever spoke last.',
        '${accuse.firstName} has been watching the door all day.',
      ];
      if (_votedForMe(s, accuse, speaker)) {
        reasons.add(
            '${accuse.firstName} put a vote on me and could not say why.');
      }
      if (s.lastBanishedId != null) {
        final gone = s.byId(s.lastBanishedId);
        if (gone != null && gone.role == Role.faithful) {
          reasons.add(
              '${accuse.firstName} pushed hard for ${gone.firstName}, and ${gone.firstName} was light.');
        }
      }
      parts.add(_pick(reasons));
    }

    if (isTraitor) {
      parts.add(_pick([
        'I am Faithful. I will say it as many times as you need.',
        'I came here to find Traitors, same as you.',
        'Put me on the list if you like. Then look at who is pushing hardest.',
      ]));
    } else if (accuse != null && !defending) {
      parts.add(_pick([
        'That is where my vote goes tonight.',
        'I could be wrong. But that is the strongest thing I have.',
        'I would rather be honest now than sorry at breakfast.',
      ]));
    }

    final text = '${_opener(speaker)} ${parts.join(' ')}';
    return text.replaceAll('  ', ' ').trim();
  }

  // ------------------------------------------------------------------ vote

  @override
  Future<AiVote> vote(GameState state, Player voter) async {
    final s = state;
    final others = _others(s, voter);
    if (others.isEmpty) {
      return AiVote(voter.id, 'No one left to vote for.');
    }

    if (voter.role == Role.traitor) {
      final partner = _coTraitor(s, voter);
      final faithful = others.where((p) => p.role == Role.faithful).toList();
      final pool = faithful.isEmpty ? others : faithful;
      pool.sort((a, b) =>
          _groupSuspicion(s, b).compareTo(_groupSuspicion(s, a)));
      // Usually ride the wave against a Faithful. Sometimes vote the partner
      // when the partner is already lost, to look clean.
      if (partner != null &&
          _groupSuspicion(s, partner) > 0.62 &&
          _rng.nextDouble() < 0.4) {
        return AiVote(
          partner.id,
          _pick([
            'I love them, but the room has spoken and I have to be honest.',
            'This hurts. I think the group sees something I missed.',
            'I would rather be wrong out loud than quiet and sorry.',
          ]),
        );
      }
      final target = pool[_rng.nextInt(pool.length.clamp(1, 3))];
      return AiVote(
        target.id,
        _pick([
          'Too many soft answers. I need a straight one.',
          'The numbers do not sit right with me.',
          'They follow the room. I do not trust that.',
          'It is a feeling, and my feelings have been right before.',
        ]),
      );
    }

    final ranked = [...others]
      ..sort((a, b) => _suspicionScore(s, voter, b)
          .compareTo(_suspicionScore(s, voter, a)));
    final target = ranked[_rng.nextInt(ranked.length.clamp(1, 2))];
    final strongest = _suspicionScore(s, voter, target);
    return AiVote(
      target.id,
      strongest > 2.2
          ? _pick([
              'I have watched them all day, and the story keeps changing.',
              'That vote last night made no sense.',
              'They are playing a game inside the game.',
            ])
          : _pick([
              'Least sure of anyone here, and that is enough for me.',
              'A hunch. I would rather act on it than sit on it.',
              'Something in the way they talk. I cannot shake it.',
            ]),
    );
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
        s.alive.where((p) => !traitorIds.contains(p.id)).toList();
    if (targets.isEmpty) {
      return 'There is nobody left to take.';
    }
    // Kill the Faithful who is most trusted, or who is closing in.
    targets.sort((a, b) {
      final trustA = 1.0 - _groupSuspicion(s, a);
      final trustB = 1.0 - _groupSuspicion(s, b);
      return trustB.compareTo(trustA);
    });
    final target = targets[_rng.nextInt(targets.length.clamp(1, 3))];
    final reason = _pick([
      '${target.firstName} is trusted by everyone. That is the danger.',
      '${target.firstName} is asking the right questions. Too many of them.',
      '${target.firstName} would never be banished. So we do it our way.',
      '${target.firstName} keeps the group calm. Take the calm away.',
      '${target.firstName} is close to the truth. I heard it at the table.',
    ]);
    return 'I say ${target.firstName} tonight. $reason';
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
    if (!murderHappened) {
      return _pick([
        'Nobody was murdered. That means one of us had a shield last night.',
        'The Traitors tried and it did not work. Someone in this room is safe.',
        'No letter this morning. The shield saved a life.',
      ]);
    }
    if (victim == null) {
      return 'Someone is missing this morning.';
    }
    final others = s.alive.where((p) => p.id != speaker.id).toList();
    Player? suspect;
    if (others.isNotEmpty) {
      others.sort((a, b) =>
          s.suspicion[speaker.id]?[b.id]?.compareTo(
              s.suspicion[speaker.id]?[a.id] ?? 0.3) ??
          0);
      suspect = others.first;
    }
    final base = _pick([
      '${victim.firstName} would have been at breakfast first. This is horrible.',
      'I heard nothing last night. Nothing at all.',
      'That seat is empty and I cannot stop looking at it.',
      '${victim.firstName} trusted the wrong person in this room.',
    ]);
    final follow = suspect == null
        ? ''
        : _pick([
            ' I keep thinking about ${suspect.firstName} and where they were.',
            ' ${suspect.firstName} was the last person to speak to ${victim.firstName}.',
            ' And I noticed ${suspect.firstName} did not seem surprised.',
            '',
          ]);
    return '$base$follow'.trim();
  }

  // ---------------------------------------------------------------- finale

  @override
  Future<bool> wantsBanishAgain(GameState state, Player speaker) async {
    final s = state;
    if (speaker.role == Role.traitor) {
      // A Traitor wants the game to end while they are still hidden.
      // But if the room is against them, one more banish can save them.
      final heat = _groupSuspicion(s, speaker);
      if (heat > 0.6 && s.alive.length > 2) return true;
      return s.alive.length <= 3 && _rng.nextDouble() < 0.25;
    }
    final others = s.alive.where((p) => p.id != speaker.id).toList();
    if (others.isEmpty) return false;
    others.sort((a, b) => _suspicionScore(s, speaker, b)
        .compareTo(_suspicionScore(s, speaker, a)));
    final top = others.first;
    final heat = _suspicionScore(s, speaker, top);
    if (heat > 2.0) return true;
    return _rng.nextDouble() < 0.3;
  }
}
