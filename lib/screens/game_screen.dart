import 'package:flutter/material.dart';

import '../app.dart';
import '../game/game_controller.dart';
import '../models/mission.dart';
import '../models/player.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/castle_header.dart';
import '../widgets/log_view.dart';
import '../widgets/player_avatar.dart';
import 'finale_view.dart';
import 'night_view.dart';
import 'round_table_view.dart';
import 'setup_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.saveNow();
      },
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final state = controller.state;
          if (state == null) {
            return const Scaffold(
              body: Center(child: Text('No run loaded.')),
            );
          }
          return Scaffold(
            body: Column(
              children: [
                CastleHeader(
                  title: _headerTitle(controller),
                  subtitle: _headerSubtitle(controller),
                  pot: state.pot,
                  height: 118,
                  trailing: _JournalButton(
                    count: state.log.length,
                    onTap: () => _openJournal(context, controller),
                  ),
                ),
                Expanded(child: _body(context, controller)),
              ],
            ),
          );
        },
      ),
    );
  }

  String _headerTitle(GameController c) {
    final s = c.state!;
    switch (c.step) {
      case GameStep.intro:
        return 'The gates';
      case GameStep.over:
        return 'The end';
      case GameStep.finale:
        return 'The last fire';
      case GameStep.night:
        return 'Night ${s.day}';
      case GameStep.roundTable:
        return 'The Round Table';
      case GameStep.mission:
        return 'Day ${s.day} mission';
      case GameStep.breakfast:
        return 'Day ${s.day}';
    }
  }

  String _headerSubtitle(GameController c) {
    final s = c.state!;
    switch (c.step) {
      case GameStep.intro:
        return 'You arrive as ${s.player.role == Role.traitor ? "a Traitor" : "a Faithful"}';
      case GameStep.breakfast:
        return 'Breakfast';
      case GameStep.mission:
        return c.mission.title;
      case GameStep.roundTable:
        return c.inRunoff ? 'Run-off vote' : 'Who is lying?';
      case GameStep.night:
        return 'Hoods and secrets';
      case GameStep.finale:
        return 'Banish, or end?';
      case GameStep.over:
        return s.winnerSide == Role.traitor ? 'The Traitors win' : 'The Faithful win';
    }
  }

  Widget _body(BuildContext context, GameController c) {
    switch (c.step) {
      case GameStep.intro:
        return _IntroView(controller: c);
      case GameStep.breakfast:
        return _LogStep(
          controller: c,
          actionLabel: 'Go to the mission',
          onAction: c.goToMission,
        );
      case GameStep.mission:
        return _MissionView(controller: c);
      case GameStep.roundTable:
        return const RoundTableView();
      case GameStep.night:
        return const NightView();
      case GameStep.finale:
        return const FinaleView();
      case GameStep.over:
        return _EndView(controller: c);
    }
  }

  void _openJournal(BuildContext context, GameController controller) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CastleColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (context, scroll) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Row(
                children: [
                  Text('The journal', style: CastleText.title),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(color: CastleColors.line, height: 1),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.only(bottom: 30),
                children: [
                  SizedBox(
                    height: 640,
                    child: LogView(
                      entries: controller.state!.log,
                      controller: ScrollController(),
                      compact: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JournalButton extends StatelessWidget {
  const _JournalButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: 'Journal',
      icon: const Icon(Icons.menu_book_outlined,
          color: CastleColors.parchment),
    );
  }
}

// ------------------------------------------------------------------- intro

class _IntroView extends StatelessWidget {
  const _IntroView({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.state!;
    final traitor = s.player.role == Role.traitor;
    final partners = s.alive
        .where((p) => p.role == Role.traitor && !p.isPlayer)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          'Ten people walk through the castle gates.',
          style: CastleText.title.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 10),
        Text(
          'Two of them are Traitors. Tonight, one Faithful will not wake up '
          'in the morning. Find the Traitors before they find you.',
          style: CastleText.body,
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: traitor
                ? CastleColors.traitorRed.withValues(alpha: 0.12)
                : CastleColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: traitor ? CastleColors.traitorRed : CastleColors.line,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    traitor ? Icons.dark_mode : Icons.light_mode,
                    color: traitor
                        ? CastleColors.traitorRed
                        : CastleColors.goldSoft,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      traitor ? 'YOU ARE A TRAITOR' : 'YOU ARE A FAITHFUL',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CastleText.label.copyWith(
                        color: traitor
                            ? CastleColors.traitorRed
                            : CastleColors.goldSoft,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                traitor
                    ? 'Your cloak is in the tower. ${partners.isEmpty ? "You stand alone." : "${partners.map((p) => p.name).join(" and ")} stands with you."} '
                        'Lie well at the table. Choose a victim every night.'
                    : 'You do not know who the Traitors are. Listen, ask, '
                        'and vote. If you banish them all, you win the pot.',
                style: CastleText.body.copyWith(fontSize: 15),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text('THE TEN', style: CastleText.label),
        const SizedBox(height: 8),
        ...s.alive.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PlayerCard(
              player: p,
              subtitle: p.isPlayer
                  ? 'You. ${p.role == Role.traitor ? "Traitor." : "Faithful."}'
                  : '${p.shortDescription} - ${p.personality}',
            ),
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Enter the castle',
          icon: Icons.castle,
          onPressed: controller.beginDay,
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- log step

class _LogStep extends StatelessWidget {
  const _LogStep({
    required this.controller,
    required this.actionLabel,
    required this.onAction,
  });

  final GameController controller;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final s = controller.state!;
    final entries =
        s.log.where((e) => e.day >= s.day - 1).toList();
    return Column(
      children: [
        Expanded(
          child: LogView(entries: entries, controller: ScrollController()),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(
            color: CastleColors.background,
            border: Border(top: BorderSide(color: CastleColors.line)),
          ),
          child: PrimaryButton(
            label: actionLabel,
            icon: Icons.arrow_forward,
            onPressed: onAction,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- mission

class _MissionView extends StatelessWidget {
  const _MissionView({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.state!;
    final result = controller.missionResult;
    final mission = controller.mission;

    if (result != null) {
      final shield = s.byId(result.shieldId);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          Text(mission.title, style: CastleText.title.copyWith(fontSize: 22)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CastleColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CastleColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      result.success
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      color: result.success
                          ? CastleColors.goldSoft
                          : CastleColors.traitorRed,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.success
                            ? 'The mission worked'
                            : 'The mission failed',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CastleText.label.copyWith(
                          color: result.success
                              ? CastleColors.goldSoft
                              : CastleColors.traitorRed,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(result.line, style: CastleText.body),
                const SizedBox(height: 10),
                Text(
                  'You chose: ${result.optionLabel}',
                  style: CastleText.small,
                ),
                Text(
                  'Added to the pot: £${result.gain}',
                  style: CastleText.small.copyWith(
                    color: CastleColors.goldSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (shield != null && shield.isPlayer) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CastleColors.surfaceHigh,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CastleColors.gold.withValues(alpha: 0.6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.shield,
                          color: CastleColors.goldSoft, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'YOU HAVE A SHIELD',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CastleText.label,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You cannot be murdered tonight. A vote can still banish you.',
                    style: CastleText.body.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  if (!controller.shieldAnnounced)
                    GhostButton(
                      label: 'Tell the group about the shield',
                      icon: Icons.campaign_outlined,
                      onPressed: controller.announceShield,
                    )
                  else
                    Text(
                      'You told them. Some believe you. Some do not.',
                      style: CastleText.small,
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Go to the Round Table',
            icon: Icons.table_restaurant_outlined,
            onPressed: controller.goToRoundTable,
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      children: [
        Text(mission.title, style: CastleText.title.copyWith(fontSize: 22)),
        const SizedBox(height: 8),
        Text(mission.brief, style: CastleText.body),
        const SizedBox(height: 6),
        Text('Pot: £${s.pot}', style: CastleText.small),
        const SizedBox(height: 18),
        ...List<Widget>.generate(mission.options.length, (index) {
          final option = mission.options[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MissionOptionCard(
              option: option,
              onTap: () => controller.chooseMissionOption(index),
            ),
          );
        }),
      ],
    );
  }
}

class _MissionOptionCard extends StatelessWidget {
  const _MissionOptionCard({required this.option, required this.onTap});

  final MissionOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CastleColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CastleColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                option.label,
                style: CastleText.body.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(option.detail, style: CastleText.small),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _Tag(text: '£${option.pot}', colour: CastleColors.goldSoft),
                  if (option.risk > 0)
                    _Tag(
                      text: 'Risk: ${(option.risk * 100).round()}%',
                      colour: CastleColors.traitorRed,
                    ),
                  if (option.shield)
                    const _Tag(text: 'Shield', colour: CastleColors.gold),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.colour});

  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colour.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colour,
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- end

class _EndView extends StatelessWidget {
  const _EndView({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.state!;
    final traitorsWon = s.winnerSide == Role.traitor;
    final won = controller.playerWon;
    final traitors = s.players.where((p) => p.role == Role.traitor).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      children: [
        Icon(
          won ? Icons.emoji_events_outlined : Icons.close,
          size: 46,
          color: won ? CastleColors.gold : CastleColors.muted,
        ),
        const SizedBox(height: 10),
        Text(
          won ? 'You won' : 'You lost',
          textAlign: TextAlign.center,
          style: CastleText.display.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 8),
        Text(
          traitorsWon
              ? 'The Traitors take the pot. ${traitors.map((t) => t.name).join(" and ")} '
                  'walk out with £${s.pot}.'
              : 'Every Traitor was banished. The Faithful left share £${s.pot}.',
          textAlign: TextAlign.center,
          style: CastleText.body,
        ),
        const SizedBox(height: 6),
        Text(
          'You were a ${s.player.role.label}.',
          textAlign: TextAlign.center,
          style: CastleText.small.copyWith(
            color: s.player.role == Role.traitor
                ? CastleColors.traitorRed
                : CastleColors.goldSoft,
          ),
        ),
        const SizedBox(height: 22),
        Text('EVERYONE', style: CastleText.label),
        const SizedBox(height: 8),
        ...s.players.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PlayerCard(
              player: p,
              showRole: true,
              subtitle: '${p.shortDescription} - ${p.exitLabel.isEmpty ? "still here" : p.exitLabel}',
            ),
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Play again',
          icon: Icons.refresh,
          onPressed: () {
            controller.clearSave();
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const SetupScreen()),
            );
          },
        ),
        const SizedBox(height: 10),
        GhostButton(
          label: 'Back to the gate',
          icon: Icons.home_outlined,
          onPressed: () {
            controller.clearSave();
            Navigator.of(context).popUntil((r) => r.isFirst);
          },
        ),
        const SizedBox(height: 14),
        Text(
          'AI: ${controller.aiStatusLine}',
          textAlign: TextAlign.center,
          style: CastleText.small.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}
