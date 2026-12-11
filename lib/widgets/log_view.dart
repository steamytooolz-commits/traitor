import 'package:flutter/material.dart';

import '../models/log_entry.dart';
import '../theme.dart';

/// Text-first journal. Used for the day log and the full journal sheet.
class LogView extends StatelessWidget {
  const LogView({
    super.key,
    required this.entries,
    this.controller,
    this.bottomPadding = 12,
    this.compact = false,
  });

  final List<LogEntry> entries;
  final ScrollController? controller;
  final double bottomPadding;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final prev = index == 0 ? null : entries[index - 1];
        return _LogLine(
          entry: entry,
          showDay: entry.day != (prev?.day ?? entry.day),
          compact: compact,
        );
      },
    );
  }
}

class _LogLine extends StatelessWidget {
  const _LogLine({
    required this.entry,
    required this.showDay,
    required this.compact,
  });

  final LogEntry entry;
  final bool showDay;
  final bool compact;

  Color get _accent {
    switch (entry.kind) {
      case LogKind.speech:
      case LogKind.player:
        return CastleColors.parchment;
      case LogKind.vote:
        return CastleColors.goldSoft;
      case LogKind.banish:
      case LogKind.murder:
        return CastleColors.traitorRed;
      case LogKind.breakfast:
        return const Color(0xFFCFA7A0);
      case LogKind.night:
        return const Color(0xFF9B8AB5);
      case LogKind.mission:
        return const Color(0xFF9CC0A8);
      case LogKind.recruit:
        return CastleColors.traitorRed;
      case LogKind.finale:
        return CastleColors.gold;
      case LogKind.morning:
      case LogKind.system:
        return CastleColors.muted;
    }
  }

  IconData? get _icon {
    switch (entry.kind) {
      case LogKind.mission:
        return Icons.flag_outlined;
      case LogKind.vote:
        return Icons.how_to_vote_outlined;
      case LogKind.banish:
        return Icons.gavel;
      case LogKind.murder:
      case LogKind.night:
        return Icons.nightlight_round;
      case LogKind.breakfast:
        return Icons.wb_twilight;
      case LogKind.recruit:
        return Icons.mail_outline;
      case LogKind.finale:
        return Icons.local_fire_department_outlined;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSpeech =
        entry.kind == LogKind.speech || entry.kind == LogKind.player;
    final isNote = entry.kind == LogKind.system ||
        entry.kind == LogKind.morning ||
        entry.kind == LogKind.finale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showDay) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Expanded(child: Divider(color: CastleColors.line)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'DAY ${entry.day}',
                  style: CastleText.label.copyWith(fontSize: 10.5),
                ),
              ),
              const Expanded(child: Divider(color: CastleColors.line)),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Padding(
          padding: EdgeInsets.only(top: isSpeech ? 10 : 6, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_icon != null && !isSpeech)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 2),
                  child: Icon(_icon, size: 15, color: _accent),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entry.speakerName != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          entry.speakerName!.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.3,
                            fontWeight: FontWeight.w700,
                            color: entry.speakerId == 'p0'
                                ? CastleColors.gold
                                : CastleColors.goldSoft,
                          ),
                        ),
                      ),
                    Text(
                      entry.text,
                      style: isSpeech
                          ? CastleText.body.copyWith(
                              fontSize: compact ? 15 : 16,
                            )
                          : CastleText.body.copyWith(
                              fontSize: compact ? 14.5 : 15.5,
                              color: isNote
                                  ? CastleColors.muted
                                  : _accent,
                              fontStyle: isNote
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
