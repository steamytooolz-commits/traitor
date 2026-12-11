import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:traitor/engine/game_engine.dart';
import 'package:traitor/models/log_entry.dart';
import 'package:traitor/models/mission.dart';
import 'package:traitor/models/player.dart';

GameState fresh({Role playerRole = Role.faithful, int seed = 7}) =>
    GameEngine.newGame(
      playerName: 'Alex',
      playerRole: playerRole,
      seed: seed,
      rng: Random(seed),
    );

List<Player> others(GameState s) =>
    s.alive.where((p) => p.id != s.playerId).toList();

/// Votes from every alive player against one target.
List<VoteRecord> pileOn(GameState s, String targetId) => s.alive
    .where((p) => p.id != targetId)
    .map((p) => VoteRecord(p.id, targetId, 'test'))
    .toList();

void main() {
  group('setup', () {
    test('ten players, player is Faithful with two AI Traitors', () {
      final s = fresh();
      expect(s.players.length, 10);
      expect(s.player.role, Role.faithful);
      expect(s.traitors.length, 2);
      expect(s.faithful.length, 8);
      expect(s.traitors.any((p) => p.isPlayer), isFalse);
    });

    test('player as Traitor has exactly one AI Traitor partner', () {
      final s = fresh(playerRole: Role.traitor);
      expect(s.player.role, Role.traitor);
      expect(s.traitors.length, 2);
      expect(s.traitors.where((p) => !p.isPlayer).length, 1);
      expect(s.faithful.length, 8);
    });

    test('empty name becomes a default name', () {
      final s = GameEngine.newGame(
        playerName: '   ',
        playerRole: Role.faithful,
        seed: 1,
      );
      expect(s.player.name, 'You');
    });

    test('suspicion starts inside 0..1 for every pair', () {
      final s = fresh();
      for (final from in s.players) {
        for (final to in s.players) {
          if (from.id == to.id) continue;
          final value = s.suspicion[from.id]![to.id]!;
          expect(value, inInclusiveRange(0.0, 1.0));
        }
      }
    });
  });

  group('votes and ties', () {
    test('majority is banished without a run-off', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(3));
      final target = others(s).first;
      final votes = pileOn(s, target.id);
      final plan = engine.planBanish(votes);
      expect(plan.needsRunOff, isFalse);
      expect(plan.targetId, target.id);
      expect(plan.tally.countFor(target.id), votes.length);
    });

    test('a tie needs a run-off between the tied players', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(3));
      final a = others(s)[0];
      final b = others(s)[1];
      final voters = s.alive.where((p) => p.id != a.id && p.id != b.id).toList();
      final votes = <VoteRecord>[];
      for (var i = 0; i < voters.length; i++) {
        votes.add(VoteRecord(voters[i].id, i.isEven ? a.id : b.id, 'tie'));
      }
      final plan = engine.planBanish(votes);
      expect(plan.needsRunOff, isTrue);
      expect(plan.tied.toSet(), {a.id, b.id});
      expect(plan.targetId, isNull);
    });

    test('run-off with one clear winner does not go to random', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(3));
      final a = others(s)[0];
      final b = others(s)[1];
      final runoff = [
        VoteRecord(s.playerId, a.id, 'run-off'),
        VoteRecord(a.id, a.id, 'not allowed but counted by tally'),
      ];
      final plan = engine.planRunOff([a.id, b.id], runoff);
      expect(plan.pickedAtRandom, isFalse);
      expect(plan.targetId, a.id);
    });

    test('run-off tie is broken at random between the tied players', () {
      final s = fresh();
      final a = others(s)[0];
      final b = others(s)[1];
      final seen = <String>{};
      for (var seed = 0; seed < 40; seed++) {
        final engine = GameEngine(
          GameEngine.newGame(
            playerName: 'Alex',
            playerRole: Role.faithful,
            seed: seed,
            rng: Random(seed),
          ),
          rng: Random(seed),
        );
        final plan = engine.planRunOff(
          [a.id, b.id],
          [
            VoteRecord(s.playerId, a.id, 'x'),
            VoteRecord(a.id, b.id, 'x'),
          ],
        );
        expect(plan.pickedAtRandom, isTrue);
        expect([a.id, b.id], contains(plan.targetId));
        seen.add(plan.targetId!);
      }
      expect(seen.length, 2, reason: 'both tied players can be picked');
    });

    test('votes are only counted for players who voted', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      final target = others(s).first;
      final tally = engine.tallyVotes([
        VoteRecord(s.playerId, target.id, 'one vote'),
      ]);
      expect(tally.countFor(target.id), 1);
      expect(tally.top, [target.id]);
      expect(tally.tied, isFalse);
    });
  });

  group('banishment', () {
    test('banished player leaves and their side is revealed', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final traitor = s.traitors.first;
      engine.banish(traitor.id);
      expect(traitor.alive, isFalse);
      expect(traitor.revealedRole, Role.traitor);
      expect(traitor.exit, ExitKind.banished);
      expect(traitor.exitDay, s.day);
      expect(s.alive.length, 9);
      expect(s.phase, Phase.night);
      expect(s.lastBanishedId, traitor.id);
      expect(s.log.last.kind, LogKind.banish);
    });

    test('banishing someone who is already out throws', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final traitor = s.traitors.first;
      engine.banish(traitor.id);
      expect(() => engine.banish(traitor.id), throwsStateError);
    });

    test('a shield does not stop a banishment', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final victim = others(s).first;
      victim.hasShield = true;
      engine.banish(victim.id);
      expect(victim.alive, isFalse);
    });
  });

  group('missions and shields', () {
    test('a successful mission adds money to the pot', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final mission = kMissions.first;
      engine.resolveMission(
        optionSource: mission,
        option: mission.options.first,
        success: true,
        shieldToId: null,
      );
      expect(s.pot, mission.options.first.pot);
      expect(s.phase, Phase.discussion);
    });

    test('a failed mission adds half the money', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final mission = kMissions.first;
      engine.resolveMission(
        optionSource: mission,
        option: mission.options.first,
        success: false,
        shieldToId: null,
      );
      expect(s.pot, mission.options.first.pot ~/ 2);
    });

    test('a mission option with a shield gives the shield', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(2));
      final mission = kMissions.firstWhere((m) => m.id == 'armoury');
      final option = mission.options.firstWhere((o) => o.shield);
      engine.resolveMission(
        optionSource: mission,
        option: option,
        success: true,
        shieldToId: s.playerId,
      );
      expect(s.player.hasShield, isTrue);
      expect(s.lastShieldId, s.playerId);
    });

    test('a shield blocks the murder, and the group finds out at breakfast',
        () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(5));
      final victim = others(s).first;
      victim.hasShield = true;
      engine.startDay();
      engine.chooseMurder(victim.id);
      engine.startDay();
      expect(victim.alive, isTrue);
      expect(s.alive.length, 10);
      expect(victim.hasShield, isFalse);
      expect(s.lastShieldId, victim.id);
      expect(
        s.log.any((e) =>
            e.kind == LogKind.breakfast &&
            e.text.contains('Nobody was murdered')),
        isTrue,
      );
    });

    test('a murder removes the victim without a goodbye', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(5));
      final victim = others(s).first;
      engine.startDay();
      engine.chooseMurder(victim.id);
      expect(s.pendingMurderId, victim.id);
      expect(victim.alive, isTrue, reason: 'not dead until breakfast');
      engine.startDay();
      expect(victim.alive, isFalse);
      expect(victim.exit, ExitKind.murdered);
      expect(victim.exitDay, 2);
      expect(s.lastMurderedId, victim.id);
      expect(s.alive.length, 9);
    });
  });

  group('recruitment', () {
    test('two Traitors cannot recruit', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      expect(engine.traitorCount, 2);
      expect(engine.canRecruit, isFalse);
    });

    test('one Traitor left may recruit a Faithful', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      engine.banish(s.traitors.first.id);
      expect(engine.traitorCount, 1);
      expect(engine.canRecruit, isTrue);
      final target = s.faithful.firstWhere((p) => !p.isPlayer);
      engine.recruit(target.id);
      expect(target.role, Role.traitor);
      expect(target.recruited, isTrue);
      expect(engine.traitorCount, 2);
      expect(s.lastRecruitDay, s.day);
    });

    test('recruiting a Traitor throws', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      final traitor = s.traitors.first;
      expect(() => engine.recruit(traitor.id), throwsStateError);
    });

    test('recruitment is blocked when only three Faithful are left', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      // Remove Faithful until three remain, and one Traitor.
      final faithfuls = s.faithful.toList();
      for (var i = 0; i < faithfuls.length - 3; i++) {
        faithfuls[i]
          ..alive = false
          ..exit = ExitKind.banished;
      }
      final traitors = s.traitors.toList();
      traitors[0]
        ..alive = false
        ..exit = ExitKind.banished;
      expect(engine.traitorCount, 1);
      expect(engine.faithfulCount, 3);
      expect(engine.canRecruit, isFalse);
    });
  });

  group('win conditions', () {
    test('no Traitors left means the Faithful win', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      for (final t in s.traitors.toList()) {
        engine.banish(t.id);
      }
      expect(engine.traitorCount, 0);
      expect(engine.winnerSide, WinSide.faithful);
    });

    test('a Traitor left at the end takes the pot', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      final traitorsLeft = s.traitors.isNotEmpty;
      engine.endGame(traitorsLeft: traitorsLeft);
      expect(s.gameEnded, isTrue);
      expect(s.winnerSide, Role.traitor);
      expect(engine.winnerSide, WinSide.traitor);
    });

    test('ending with no Traitors gives the Faithful the pot', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      engine.endGame(traitorsLeft: false);
      expect(s.winnerSide, Role.faithful);
      expect(engine.winnerSide, WinSide.faithful);
    });

    test('the endgame starts at four players', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      expect(engine.inEndgame, isFalse);
      final list = s.alive.toList();
      for (var i = 0; i < list.length - 4; i++) {
        list[i]
          ..alive = false
          ..exit = ExitKind.murdered;
      }
      expect(s.alive.length, 4);
      expect(engine.inEndgame, isTrue);
    });
  });

  group('suspicion', () {
    test('suspicion is clamped to 0..1', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      final a = s.players[0];
      final b = s.players[1];
      engine.addSuspicion(a.id, b.id, 5);
      expect(engine.suspicionOf(a.id, b.id), 1.0);
      engine.addSuspicion(a.id, b.id, -9);
      expect(engine.suspicionOf(a.id, b.id), 0.0);
    });

    test('ranking puts the most suspected player first', () {
      final s = fresh();
      final engine = GameEngine(s, rng: Random(1));
      final suspect = others(s).first;
      engine.addSuspicionFromAll(suspect.id, 0.9);
      final ranked = engine.rankedSuspicion(s.playerId);
      expect(ranked.first.id, suspect.id);
    });
  });

  group('save and load', () {
    test('a run survives a JSON round trip', () {
      final s = fresh(playerRole: Role.traitor, seed: 11);
      final engine = GameEngine(s, rng: Random(11));
      engine.startDay();
      final victim = s.faithful.first;
      engine.chooseMurder(victim.id);
      engine.startDay();
      final mission = kMissions.first;
      engine.resolveMission(
        optionSource: mission,
        option: mission.options[1],
        success: true,
        shieldToId: null,
      );
      engine.banish(s.faithful.first.id);
      s.lastVotes = [VoteRecord(s.playerId, s.players[1].id, 'because')];

      final json = s.toJson();
      final back = GameState.fromJson(json);

      expect(back.day, s.day);
      expect(back.pot, s.pot);
      expect(back.phase, s.phase);
      expect(back.playerId, s.playerId);
      expect(back.players.length, 10);
      expect(back.player.role, Role.traitor);
      expect(back.log.length, s.log.length);
      expect(back.lastVotes.single.reason, 'because');
      expect(back.lastMurderedId, s.lastMurderedId);
      expect(back.lastBanishedId, s.lastBanishedId);
      for (final p in s.players) {
        expect(back.byId(p.id)!.role, p.role);
        expect(back.byId(p.id)!.alive, p.alive);
      }
      expect(back.suspicion.keys.length, 10);
    });
  });
}
