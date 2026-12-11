import 'package:flutter/material.dart';

import '../models/player.dart';
import '../theme.dart';

class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.player,
    this.size = 46,
    this.showShield = true,
  });

  final Player player;
  final double size;
  final bool showShield;

  @override
  Widget build(BuildContext context) {
    final dead = !player.alive;
    final colour = CastleColors.avatar(player.colorIndex);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colour,
                  Color.lerp(colour, Colors.black, 0.45)!,
                ],
              ),
              border: Border.all(
                color: player.isPlayer
                    ? CastleColors.gold
                    : CastleColors.line,
                width: player.isPlayer ? 2 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              player.initials,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                color: dead
                    ? CastleColors.muted.withValues(alpha: 0.7)
                    : CastleColors.parchment,
              ),
            ),
          ),
          if (dead)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.55),
                ),
                child: Icon(
                  player.exit == ExitKind.murdered
                      ? Icons.close
                      : Icons.remove,
                  color: CastleColors.blood,
                  size: size * 0.4,
                ),
              ),
            ),
          if (showShield && player.hasShield)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: CastleColors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.shield,
                  size: size * 0.32,
                  color: CastleColors.goldSoft,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A full card: avatar, name, age and job. Optional side reveal.
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.player,
    this.onTap,
    this.selected = false,
    this.showRole = false,
    this.trailing,
    this.subtitle,
  });

  final Player player;
  final VoidCallback? onTap;
  final bool selected;
  final bool showRole;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final role = showRole ? player.role : player.revealedRole;
    final dim = !player.alive;
    return Opacity(
      opacity: dim ? 0.55 : 1,
      child: Material(
        color: selected ? CastleColors.surfaceHigh : CastleColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? CastleColors.gold : CastleColors.line,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                PlayerAvatar(player: player, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              player.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (player.isPlayer)
                            const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Text(
                                'YOU',
                                style: TextStyle(
                                  fontSize: 10,
                                  letterSpacing: 1.2,
                                  color: CastleColors.gold,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle ?? player.shortDescription,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CastleText.small.copyWith(fontSize: 13),
                      ),
                      if (role != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            role == Role.traitor ? 'TRAITOR' : 'FAITHFUL',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                              color: role == Role.traitor
                                  ? CastleColors.traitorRed
                                  : CastleColors.goldSoft,
                            ),
                          ),
                        ),
                      if (!player.alive && player.exitLabel.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            player.exitLabel,
                            style: CastleText.small.copyWith(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
                if (selected)
                  const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Icon(Icons.check_circle,
                        color: CastleColors.gold, size: 20),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
