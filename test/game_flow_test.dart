import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traitor/ai/heuristic_brain.dart';
import 'package:traitor/ai/llm_brain.dart';
import 'package:traitor/ai/model_manager.dart';
import 'package:traitor/game/game_controller.dart';
import 'package:traitor/models/player.dart';

/// Plays whole runs with the fast brain, no model and no UI.
/// This is the safety net for the game loop: every step, every branch.
Future<GameController> playOneRun({required int seed, required Role side}) async {
  SharedPreferences.setMockInitialValues({});
  final fast = HeuristicBrain(rng: Random(seed));
  final models = ModelManager();
  final controller = GameController(
    models: models,
    fastBrain: fast,
    llmBrain: LlmBrain(models: models, fallback: fast, rng: Random(seed)),
    rng: Random(seed),
  );
  await controller.newGame(name: 'Alex', role: side);

  for (var step = 0; step < 400; step++) {
    final state = controller.state!;
    switch (controller.step) {
      case GameStep.intro:
        await controller.beginDay();
        break;
      case GameStep.breakfast:
        await controller.goToMission();
        break;
      case GameStep.mission:
        await controller.chooseMissionOption(0);
        await controller.goToRoundTable();
        break;
      case GameStep.roundTable:
        if (controller.banishedToday != null) {
          await controller.afterBanishment();
          break;
        }
        await controller.startSpeeches();
        if (controller.inRunoff) {
          final candidates = state.alive
              .where((p) =>
                  controller.runoffCandidates.contains(p.id) &&
                  p.id != state.playerId)
              .toList();
          if (candidates.isNotEmpty && !controller.playerVoted) {
            await controller.submitRunoffVote(candidates.first.id, 'test');
          } else if (controller.votesReady) {
            while (controller.banishedToday == null &&
                controller.revealedCount <
                    controller.orderedRunoffVotes.length) {
              await controller.revealNextRunoffVote();
            }
          } else {
            await controller.collectRunoffAiVotes();
          }
        } else if (!controller.playerVoted) {
          final target =
              state.alive.firstWhere((p) => p.id != state.playerId);
          await controller.submitPlayerVote(target.id, 'test vote');
        } else if (!controller.votesReady) {
          await controller.collectAiVotes();
        } else {
          while (controller.banishedToday == null &&
              controller.revealedCount < controller.orderedVotes.length) {
            await controller.revealNextVote();
          }
        }
        break;
      case GameStep.night:
        if (state.player.role == Role.traitor) {
          await controller.traitorTalk();
          final victim =
              state.alive.firstWhere((p) => p.role == Role.faithful);
          await controller.chooseMurder(victim.id);
        } else {
          await controller.runAiNight();
          if (controller.recruitOfferPending) {
            await controller.answerRecruitOffer(true);
          }
        }
        await controller.continueAfterNight();
        break;
      case GameStep.finale:
        if (controller.playerFinaleChoice == null) {
          await controller.castFinaleVote(true);
        } else {
          final before = controller.step;
          await controller.revealNextFinaleVote();
          if (controller.step == before &&
              !controller.finaleVoteOpen &&
              controller.finaleRevealed >=
                  controller.finaleChoices.length) {
            await controller.revealNextFinaleVote();
          }
        }
        break;
      case GameStep.over:
        return controller;
    }
  }
  fail('The run did not end inside 400 steps');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('full runs', () {
    for (final side in Role.values) {
      test('a ${side.name} run reaches an ending', () async {
        final controller = await playOneRun(seed: 21, side: side);
        expect(controller.step, GameStep.over);
        final state = controller.state!;
        expect(state.gameEnded, isTrue);
        expect(state.winnerSide, isNotNull);
        expect(state.log, isNotEmpty);
        expect(state.alive.length, lessThan(10));
        // A Traitor still in the game takes the pot.
        if (state.winnerSide == Role.traitor) {
          expect(state.traitors, isNotEmpty);
        } else {
          expect(state.traitors, isEmpty);
        }
      });
    }

    test('ten different runs all end with a legal result', () async {
      for (var seed = 1; seed <= 10; seed++) {
        // Each run is a full game; give the loop room on slow machines.
        final controller =
            await playOneRun(seed: seed, side: Role.faithful);
        expect(controller.step, GameStep.over);
        final state = controller.state!;
        if (state.winnerSide == Role.faithful) {
          expect(state.traitors, isEmpty);
        }
        expect(state.alive.length, greaterThanOrEqualTo(2));
      }
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('a saved run can be loaded again', () async {
      SharedPreferences.setMockInitialValues({});
      final fast = HeuristicBrain(rng: Random(3));
      final models = ModelManager();
      final controller = GameController(
        models: models,
        fastBrain: fast,
        llmBrain: LlmBrain(models: models, fallback: fast),
        rng: Random(3),
      );
      await controller.newGame(name: 'Sam', role: Role.faithful);
      await controller.beginDay();
      await controller.goToMission();
      await controller.chooseMissionOption(1);
      await controller.saveNow();

      final fresh = GameController(
        models: models,
        fastBrain: fast,
        llmBrain: LlmBrain(models: models, fallback: fast),
      );
      final loaded = await fresh.loadSaved();
      expect(loaded, isTrue);
      expect(fresh.state!.player.name, 'Sam');
      expect(fresh.state!.pot, controller.state!.pot);
      expect(fresh.state!.day, 1);
      expect(fresh.step, GameStep.mission);
    });
  });
}
