import 'package:flutter/material.dart';

import '../app.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/player_avatar.dart';

class FinaleView extends StatelessWidget {
  const FinaleView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    final state = controller.state!;
    final choice = controller.playerFinaleChoice;
    final again = controller.finaleChoices.values.where((v) => v).length;
    final end = controller.finaleChoices.values.where((v) => !v).length;

    if (choice == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          const Icon(Icons.local_fire_department_outlined,
              size: 42, color: CastleColors.gold),
          const SizedBox(height: 14),
          Text(
            'The last fire',
            textAlign: TextAlign.center,
            style: CastleText.display.copyWith(fontSize: 27),
          ),
          const SizedBox(height: 8),
          Text(
            '${state.alive.length} players are left. '
            'If a Traitor is still here when the game ends, the Traitors take '
            'the whole pot.',
            textAlign: TextAlign.center,
            style: CastleText.body,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: state.alive
                .map((p) => Chip(
                      avatar: PlayerAvatar(player: p, size: 20, showShield: false),
                      label: Text(p.firstName),
                      backgroundColor: CastleColors.surface,
                      side: const BorderSide(color: CastleColors.line),
                      labelStyle: const TextStyle(fontSize: 13),
                    ))
                .toList(),
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Banish again',
            icon: Icons.gavel,
            onPressed: () => controller.castFinaleVote(true),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: 'End the game here',
            icon: Icons.flag_outlined,
            onPressed: () => controller.castFinaleVote(false),
          ),
          const SizedBox(height: 14),
          Text(
            'You can end it now. But a Traitor who is still here wins.',
            textAlign: TextAlign.center,
            style: CastleText.small.copyWith(fontSize: 12.5),
          ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            children: [
              Text(
                choice ? 'You voted to banish again.' : 'You voted to end the game.',
                style: CastleText.title.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 8),
              Text(
                'Every player says what they want. Then the group decides.',
                style: CastleText.small,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Score(label: 'Banish again', value: again),
                  const SizedBox(width: 12),
                  _Score(label: 'End the game', value: end),
                ],
              ),
              const SizedBox(height: 18),
              ...state.alive.map((p) {
                final decided = controller.finaleChoices[p.id];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PlayerCard(
                    player: p,
                    subtitle: decided == null
                        ? 'Not spoken yet'
                        : decided
                            ? 'Wants to banish again'
                            : 'Wants to end the game',
                  ),
                );
              }),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(
            color: CastleColors.background,
            border: Border(top: BorderSide(color: CastleColors.line)),
          ),
          child: controller.finaleVoteOpen
              ? PrimaryButton(
                  label: 'Ask the table',
                  icon: Icons.groups,
                  onPressed: controller.revealNextFinaleVote,
                )
              : PrimaryButton(
                  label: 'Next',
                  icon: Icons.arrow_forward,
                  onPressed: controller.revealNextFinaleVote,
                ),
        ),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: CastleColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CastleColors.line),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: CastleText.title.copyWith(fontSize: 22),
            ),
            Text(label, style: CastleText.small.copyWith(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
