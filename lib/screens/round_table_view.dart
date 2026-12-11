import 'package:flutter/material.dart';

import '../app.dart';
import '../game/game_controller.dart';
import '../models/log_entry.dart';
import '../models/player.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/log_view.dart';
import '../widgets/player_avatar.dart';
import '../widgets/vote_picker.dart';

/// The Round Table: speeches, your vote, the reveal, the banishment.
class RoundTableView extends StatefulWidget {
  const RoundTableView({super.key});

  @override
  State<RoundTableView> createState() => _RoundTableViewState();
}

class _RoundTableViewState extends State<RoundTableView> {
  bool _started = false;
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.startSpeeches();
      });
    }
    final state = controller.state!;
    final player = state.player;

    if (controller.banishedToday != null) {
      return _BanishResult(player: controller.banishedToday!);
    }

    final showVote = controller.speechesDone && !controller.playerVoted;
    if (showVote) {
      final candidates = controller.inRunoff
          ? state.alive
              .where((p) =>
                  controller.runoffCandidates.contains(p.id) &&
                  p.id != player.id)
              .toList()
          : state.alive.where((p) => p.id != player.id).toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (controller.inRunoff) _RunoffBanner(count: candidates.length),
          VotePicker(
            candidates: candidates,
            title: controller.inRunoff ? 'Run-off vote' : 'Your vote',
            submitLabel:
                controller.inRunoff ? 'Vote in the run-off' : 'Lock in your vote',
            cannotVoteReason: candidates.isEmpty
                ? 'You are in the tie. You cannot vote in your own run-off.'
                : null,
            onSubmit: (id, reason) {
              if (controller.inRunoff) {
                controller.submitRunoffVote(id, reason);
              } else {
                controller.submitPlayerVote(id, reason);
              }
            },
          ),
          if (candidates.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: PrimaryButton(
                label: 'Hear the votes',
                onPressed: () {
                  if (!controller.votesReady) {
                    controller.collectRunoffAiVotes();
                  }
                },
              ),
            ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: _VoteJournal(scroll: _scroll)),
        _BottomBar(
          child: _buildAction(context, controller),
        ),
      ],
    );
  }

  Widget _buildAction(BuildContext context, GameController controller) {
    if (controller.speechesRunning) {
      return const _Hint(
        text: 'The table is talking. Listen, and watch who looks away.',
        busy: true,
      );
    }

    if (controller.playerVoted && !controller.votesReady) {
      if (controller.aiVotesRunning) {
        return const _Hint(text: 'The others are voting.', busy: true);
      }
      return PrimaryButton(
        label: 'Hear the other votes',
        icon: Icons.groups,
        onPressed: controller.collectAiVotes,
      );
    }

    if (controller.votesReady) {
      final total = controller.inRunoff
          ? controller.orderedRunoffVotes.length
          : controller.orderedVotes.length;
      final left = total - controller.revealedCount;
      return PrimaryButton(
        label: left > 0 ? 'Reveal the next vote' : 'Reveal the result',
        icon: Icons.how_to_vote,
        onPressed: () {
          if (controller.inRunoff) {
            controller.revealNextRunoffVote();
          } else {
            controller.revealNextVote();
          }
        },
      );
    }

    return const _Hint(text: 'The table is quiet. It is your turn.');
  }
}

class _VoteJournal extends StatelessWidget {
  const _VoteJournal({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    final state = controller.state!;
    final entries = state.log
        .where((e) =>
            e.day == state.day &&
            (e.kind == LogKind.speech ||
                e.kind == LogKind.vote ||
                e.kind == LogKind.system ||
                e.kind == LogKind.player ||
                e.kind == LogKind.finale))
        .toList();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
    return Column(
      children: [
        if (controller.inRunoff) _RunoffBanner(count: controller.runoffCandidates.length),
        Expanded(
          child: LogView(entries: entries, controller: scroll),
        ),
        if (controller.revealedCount > 0 || controller.votesReady)
          _TallyStrip(controller: controller),
      ],
    );
  }
}

class _TallyStrip extends StatelessWidget {
  const _TallyStrip({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    if (s == null) return const SizedBox.shrink();
    final votes = controller.inRunoff
        ? controller.orderedRunoffVotes
        : controller.orderedVotes;
    final revealed = votes.take(controller.revealedCount).toList();
    final counts = <String, int>{};
    for (final v in revealed) {
      counts[v.targetId] = (counts[v.targetId] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: CastleColors.surface,
        border: Border(top: BorderSide(color: CastleColors.line)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        children: sorted.map((e) {
          final p = s.byId(e.key);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlayerAvatar(player: p!, size: 20, showShield: false),
              const SizedBox(width: 5),
              Text(
                '${p.firstName} ${e.value}',
                style: const TextStyle(
                  fontSize: 13,
                  color: CastleColors.goldSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _RunoffBanner extends StatelessWidget {
  const _RunoffBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CastleColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CastleColors.blood),
      ),
      child: Text(
        'A tie. The run-off is open. Those tied cannot vote.',
        style: CastleText.body.copyWith(fontSize: 14.5),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, this.busy = false});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (busy)
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: CastleColors.gold,
              ),
            ),
          ),
        Expanded(
          child: Text(text, style: CastleText.small.copyWith(fontSize: 14)),
        ),
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: CastleColors.background,
        border: Border(top: BorderSide(color: CastleColors.line)),
      ),
      child: child,
    );
  }
}

class _BanishResult extends StatelessWidget {
  const _BanishResult({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    final traitor = player.role == Role.traitor;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        Center(child: PlayerAvatar(player: player, size: 92)),
        const SizedBox(height: 14),
        Text(
          '${player.name} leaves the castle',
          textAlign: TextAlign.center,
          style: CastleText.title.copyWith(fontSize: 23),
        ),
        const SizedBox(height: 6),
        Text(
          player.exitLabel,
          textAlign: TextAlign.center,
          style: CastleText.small,
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: traitor
                ? CastleColors.traitorRed.withValues(alpha: 0.12)
                : CastleColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: traitor ? CastleColors.traitorRed : CastleColors.line,
              width: traitor ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                traitor ? Icons.dark_mode : Icons.light_mode,
                color: traitor ? CastleColors.traitorRed : CastleColors.goldSoft,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                traitor ? 'TRAITOR' : 'FAITHFUL',
                style: TextStyle(
                  fontSize: 20,
                  letterSpacing: 3,
                  fontWeight: FontWeight.w800,
                  color:
                      traitor ? CastleColors.traitorRed : CastleColors.goldSoft,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                traitor
                    ? 'The cloak comes off. The group has one Traitor fewer.'
                    : 'A light went out. The Traitors are still here.',
                textAlign: TextAlign.center,
                style: CastleText.body.copyWith(fontSize: 14.5),
              ),
            ],
          ),
        ),
        if (controller.tieAtRandom) ...[
          const SizedBox(height: 12),
          Text(
            'The run-off was tied again, so the decision was made at random.',
            textAlign: TextAlign.center,
            style: CastleText.small,
          ),
        ],
        const SizedBox(height: 22),
        PrimaryButton(
          label: controller.roundTableIsFinale
              ? 'The game continues'
              : 'Leave the table',
          icon: Icons.arrow_forward,
          onPressed: controller.afterBanishment,
        ),
      ],
    );
  }
}
