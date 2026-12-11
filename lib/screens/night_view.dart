import 'package:flutter/material.dart';

import '../app.dart';
import '../game/game_controller.dart';
import '../models/player.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/player_avatar.dart';

class NightView extends StatefulWidget {
  const NightView({super.key});

  @override
  State<NightView> createState() => _NightViewState();
}

class _NightViewState extends State<NightView> {
  bool _started = false;
  String? _targetId;
  bool _recruitMode = false;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context).controller;
    final state = controller.state!;
    final player = state.player;

    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (player.role == Role.traitor) {
          controller.traitorTalk();
        } else {
          controller.runAiNight();
        }
      });
    }

    if (player.role == Role.traitor) {
      return _traitorNight(context, controller, player);
    }
    return _faithfulNight(context, controller);
  }

  // ------------------------------------------------------------ traitor side

  Widget _traitorNight(
      BuildContext context, GameController controller, Player player) {
    final state = controller.state!;
    final partner = controller.otherTraitors;
    final targets = state.alive
        .where((p) => p.role == Role.faithful)
        .toList();
    final selected = targets.where((p) => p.id == _targetId).toList();
    final canRecruit = controller.engine!.canRecruit;

    if (controller.nightIsOver) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        children: [
          const _TowerHeader(),
          const SizedBox(height: 20),
          Text(
            'The letter is sealed. You pull the hood down and walk back '
            'through the cold corridor.',
            style: CastleText.body.copyWith(fontSize: 16.5),
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Leave the tower',
            icon: Icons.door_front_door_outlined,
            onPressed: controller.continueAfterNight,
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
              const _TowerHeader(),
              const SizedBox(height: 16),
              if (controller.nightTalkRunning)
                Text('The others pull their hoods up...', style: CastleText.small),
              if (controller.nightLine != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: CastleColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: CastleColors.traitorRed.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (partner.isNotEmpty)
                        Text(
                          partner.first.name.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.3,
                            color: CastleColors.traitorRed,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(controller.nightLine!,
                          style: CastleText.body.copyWith(fontSize: 15.5)),
                    ],
                  ),
                ),
              if (partner.isEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'You are the last Traitor. The tower is quiet, and the '
                  'choice is yours alone.',
                  style: CastleText.small,
                ),
              ],
              const SizedBox(height: 20),
              if (canRecruit)
                _ModeSwitch(
                  recruit: _recruitMode,
                  onChanged: (v) => setState(() {
                    _recruitMode = v;
                    _targetId = null;
                  }),
                ),
              const SizedBox(height: 12),
              Text(
                _recruitMode
                    ? 'Offer the cloak to one Faithful'
                    : 'Choose who to murder',
                style: CastleText.label,
              ),
              const SizedBox(height: 6),
              Text(
                _recruitMode
                    ? 'The Faithful may refuse. If they accept, they join you.'
                    : 'A shield will block the murder. You will not know who has one.',
                style: CastleText.small.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 10),
              ...targets.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PlayerCard(
                    player: p,
                    selected: p.id == _targetId,
                    onTap: () => setState(() => _targetId = p.id),
                  ),
                ),
              ),
              if (targets.isEmpty)
                Text('There are no Faithful left to choose.',
                    style: CastleText.body),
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
          child: PrimaryButton(
            label: _recruitMode
                ? (selected.isEmpty
                    ? 'Choose a Faithful'
                    : 'Send the letter to ${selected.first.firstName}')
                : (selected.isEmpty
                    ? 'Choose a victim'
                    : 'Murder ${selected.first.firstName}'),
            icon: _recruitMode ? Icons.mail_outline : Icons.dark_mode,
            onPressed: selected.isEmpty
                ? null
                : () {
                    if (_recruitMode) {
                      controller.chooseRecruit(selected.first.id);
                    } else {
                      controller.chooseMurder(selected.first.id);
                    }
                  },
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------- faithful side

  Widget _faithfulNight(BuildContext context, GameController controller) {
    if (controller.recruitOfferPending) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
        children: [
          const Icon(Icons.mail_outline,
              size: 44, color: CastleColors.goldSoft),
          const SizedBox(height: 14),
          Text('A letter under your door',
              textAlign: TextAlign.center,
              style: CastleText.title.copyWith(fontSize: 22)),
          const SizedBox(height: 10),
          Text(
            controller.recruitUltimatum
                ? 'The Traitors know you are close. They offer you a cloak. '
                    'There is no way to refuse this one. Accept, or leave the castle.'
                : 'The Traitors are one short. They want you. '
                    'You can take the cloak, or you can stay a Faithful.',
            style: CastleText.body,
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Take the cloak',
            icon: Icons.dark_mode,
            onPressed: () => controller.answerRecruitOffer(true),
          ),
          if (!controller.recruitUltimatum) ...[
            const SizedBox(height: 10),
            GhostButton(
              label: 'Refuse. Stay Faithful.',
              onPressed: () => controller.answerRecruitOffer(false),
            ),
          ],
        ],
      );
    }

    final over = controller.nightIsOver;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 28),
      children: [
        Icon(Icons.bedtime_outlined,
            size: 46, color: CastleColors.muted.withValues(alpha: 0.8)),
        const SizedBox(height: 16),
        Text(
          'The castle is silent',
          textAlign: TextAlign.center,
          style: CastleText.title.copyWith(fontSize: 23),
        ),
        const SizedBox(height: 10),
        Text(
          over
              ? 'You hear a door somewhere above you. Then nothing. '
                  'Morning is a long way off.'
              : 'You lie still and listen. Somewhere in the tower, a door opens.',
          textAlign: TextAlign.center,
          style: CastleText.body,
        ),
        const SizedBox(height: 26),
        PrimaryButton(
          label: over ? 'Wake at dawn' : 'Wait for morning',
          icon: Icons.wb_twilight,
          busy: !over,
          onPressed: over ? controller.continueAfterNight : null,
        ),
      ],
    );
  }
}

class _TowerHeader extends StatelessWidget {
  const _TowerHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A1520), Color(0xFF140F18)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CastleColors.traitorRed.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_fire_department,
                  color: CastleColors.traitorRed, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'THE TOWER ROOM',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CastleText.label,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Hoods up. Voices low. One name tonight.',
            style: CastleText.title.copyWith(fontSize: 19),
          ),
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.recruit, required this.onChanged});

  final bool recruit;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ModeButton(
            label: 'Murder',
            selected: !recruit,
            onTap: () => onChanged(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ModeButton(
            label: 'Recruit',
            selected: recruit,
            onTap: () => onChanged(true),
          ),
        ),
      ],
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? CastleColors.surfaceHigh : CastleColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? CastleColors.traitorRed : CastleColors.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: selected ? CastleColors.parchment : CastleColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}
