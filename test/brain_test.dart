import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:traitor/ai/heuristic_brain.dart';
import 'package:traitor/engine/game_engine.dart';
import 'package:traitor/models/player.dart';

void main() {
  group('heuristic brain', () {
    test('every AI player votes for a living player, never itself', () async {
      for (var seed = 0; seed < 12; seed++) {
        final state = GameEngine.newGame(
          playerName: 'Alex',
          playerRole: Role.faithful,
          seed: seed,
          rng: Random(seed),
        );
        final engine = GameEngine(state, rng: Random(seed));
        engine.startDay();
        final brain = HeuristicBrain(rng: Random(seed));
        for (final ai in state.alive.where((p) => !p.isPlayer)) {
          final vote = await brain.vote(state, ai);
          expect(vote.targetId, isNot(ai.id));
          final target = state.byId(vote.targetId);
          expect(target, isNotNull);
          expect(target!.alive, isTrue);
          expect(vote.reason.trim(), isNotEmpty);
        }
      }
    });

    test('a Traitor does not vote their partner while the partner is safe',
        () async {
      for (var seed = 0; seed < 10; seed++) {
        final state = GameEngine.newGame(
          playerName: 'Alex',
          playerRole: Role.traitor,
          seed: seed,
          rng: Random(seed),
        );
        final partner =
            state.traitors.firstWhere((p) => !p.isPlayer);
        final brain = HeuristicBrain(rng: Random(seed));
        final vote = await brain.vote(state, state.player);
        expect(vote.targetId, isNot(partner.id));
        expect(state.byId(vote.targetId)!.role, Role.faithful);
      }
    });

    test('speeches are in character, short and non-empty', () async {
      final state = GameEngine.newGame(
        playerName: 'Alex',
        playerRole: Role.faithful,
        seed: 4,
        rng: Random(4),
      );
      final engine = GameEngine(state, rng: Random(4));
      engine.startDay();
      final brain = HeuristicBrain(rng: Random(4));
      for (final ai in state.alive.where((p) => !p.isPlayer)) {
        final speech = await brain.speech(state, ai);
        expect(speech.trim(), isNotEmpty);
        expect(speech.length, lessThan(400));
      }
    });

    test('murder talk names a Faithful to kill', () async {
      final state = GameEngine.newGame(
        playerName: 'Alex',
        playerRole: Role.traitor,
        seed: 9,
        rng: Random(9),
      );
      final engine = GameEngine(state, rng: Random(9));
      engine.startDay();
      final brain = HeuristicBrain(rng: Random(9));
      final talk = await brain.murderTalk(
        state,
        state.player,
        state.traitors,
      );
      final faithfulNames = state.faithful.map((p) => p.firstName).toList();
      expect(
        faithfulNames.any(talk.contains),
        isTrue,
        reason: 'The line should name a legal target: $talk',
      );
    });

    test('breakfast reaction explains a blocked murder', () async {
      final state = GameEngine.newGame(
        playerName: 'Alex',
        playerRole: Role.faithful,
        seed: 2,
        rng: Random(2),
      );
      final engine = GameEngine(state, rng: Random(2));
      engine.startDay();
      final brain = HeuristicBrain(rng: Random(2));
      final speaker = state.alive.firstWhere((p) => !p.isPlayer);
      final line = await brain.breakfastReaction(
        state,
        speaker,
        victim: null,
        murderHappened: false,
      );
      expect(line.toLowerCase(), contains('shield'));
    });

    test('a Faithful sometimes wants one more banish', () async {
      final state = GameEngine.newGame(
        playerName: 'Alex',
        playerRole: Role.faithful,
        seed: 6,
        rng: Random(6),
      );
      final brain = HeuristicBrain(rng: Random(6));
      final wants = await brain.wantsBanishAgain(state, state.player);
      expect(wants, isA<bool>());
    });
  });
}
