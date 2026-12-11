import 'package:flutter/material.dart';

import '../models/player.dart';
import '../theme.dart';
import 'buttons.dart';
import 'player_avatar.dart';

/// Pick one player and add a short reason. Used at every Round Table.
class VotePicker extends StatefulWidget {
  const VotePicker({
    super.key,
    required this.candidates,
    required this.onSubmit,
    this.title = 'Your vote',
    this.submitLabel = 'Lock in your vote',
    this.cannotVoteReason,
  });

  final List<Player> candidates;
  final void Function(String targetId, String reason) onSubmit;
  final String title;
  final String submitLabel;
  final String? cannotVoteReason;

  @override
  State<VotePicker> createState() => _VotePickerState();
}

class _VotePickerState extends State<VotePicker> {
  String? _targetId;
  final TextEditingController _reason = TextEditingController();

  static const List<String> _chips = [
    'Too quiet',
    'Weak answers',
    'Changed their story',
    'Voted for me',
    'Just a feeling',
  ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cannotVoteReason != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CastleColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CastleColors.line),
        ),
        child: Text(widget.cannotVoteReason!, style: CastleText.body),
      );
    }
    final target = widget.candidates.firstWhere(
      (p) => p.id == _targetId,
      orElse: () => widget.candidates.first,
    );
    final hasTarget = _targetId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title.toUpperCase(), style: CastleText.label),
        const SizedBox(height: 8),
        ...widget.candidates.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PlayerCard(
              player: p,
              selected: p.id == _targetId,
              onTap: () => setState(() => _targetId = p.id),
            ),
          ),
        ),
        if (hasTarget) ...[
          const SizedBox(height: 6),
          Text('Why ${target.firstName}?', style: CastleText.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _chips
                .map(
                  (chip) => ActionChip(
                    label: Text(chip,
                        style: const TextStyle(fontSize: 13.5)),
                    backgroundColor: CastleColors.surface,
                    side: const BorderSide(color: CastleColors.line),
                    onPressed: () {
                      _reason.text = chip;
                      setState(() {});
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _reason,
            maxLength: 90,
            maxLines: 2,
            minLines: 1,
            style: CastleText.body.copyWith(fontSize: 15),
            decoration: const InputDecoration(
              hintText: 'Say it in your own words (optional)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: widget.submitLabel,
            icon: Icons.lock_outline,
            onPressed: () => widget.onSubmit(
              target.id,
              _reason.text.trim().isEmpty
                  ? 'That is how I feel.'
                  : _reason.text.trim(),
            ),
          ),
        ],
      ],
    );
  }
}
