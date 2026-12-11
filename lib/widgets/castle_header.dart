import 'package:flutter/material.dart';

import '../theme.dart';

/// The castle scene at the top of the game screen.
class CastleHeader extends StatelessWidget {
  const CastleHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.pot,
    this.trailing,
    this.height = 132,
  });

  final String title;
  final String? subtitle;
  final int? pot;
  final Widget? trailing;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      height: height + top,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B1420), Color(0xFF0D0B11)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _CastlePainter()),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: top + 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CastleText.label.copyWith(fontSize: 11.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CastleText.title.copyWith(fontSize: 22),
                      ),
                    ],
                  ),
                ),
                if (pot != null) _PotChip(pot: pot!),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PotChip extends StatelessWidget {
  const _PotChip({required this.pot});

  final int pot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CastleColors.gold.withValues(alpha: 0.5)),
      ),
      child: Text(
        '£$pot',
        style: const TextStyle(
          color: CastleColors.goldSoft,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _CastlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height;
    final wall = Paint()..color = const Color(0xFF191320);
    final path = Path()
      ..moveTo(0, base)
      ..lineTo(0, base - 34)
      ..lineTo(size.width * 0.12, base - 34)
      ..lineTo(size.width * 0.12, base - 62)
      ..lineTo(size.width * 0.2, base - 62)
      ..lineTo(size.width * 0.2, base - 34)
      ..lineTo(size.width * 0.34, base - 34)
      ..lineTo(size.width * 0.34, base - 88)
      ..lineTo(size.width * 0.38, base - 96)
      ..lineTo(size.width * 0.42, base - 88)
      ..lineTo(size.width * 0.42, base - 34)
      ..lineTo(size.width * 0.58, base - 34)
      ..lineTo(size.width * 0.58, base - 74)
      ..lineTo(size.width * 0.66, base - 74)
      ..lineTo(size.width * 0.66, base - 34)
      ..lineTo(size.width * 0.78, base - 34)
      ..lineTo(size.width * 0.78, base - 56)
      ..lineTo(size.width * 0.86, base - 56)
      ..lineTo(size.width * 0.86, base - 34)
      ..lineTo(size.width, base - 34)
      ..lineTo(size.width, base)
      ..close();
    canvas.drawPath(path, wall);

    // A few lit windows.
    final candle = Paint()
      ..color = CastleColors.gold.withValues(alpha: 0.55);
    final spots = [
      Offset(size.width * 0.36, base - 74),
      Offset(size.width * 0.4, base - 56),
      Offset(size.width * 0.61, base - 56),
      Offset(size.width * 0.8, base - 44),
      Offset(size.width * 0.16, base - 48),
    ];
    for (final spot in spots) {
      canvas.drawRect(
        Rect.fromCenter(center: spot, width: 4, height: 7),
        candle,
      );
    }

    // Mist.
    final mist = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Color(0xFF0D0B11)],
      ).createShader(Rect.fromLTWH(0, base - 70, size.width, 70));
    canvas.drawRect(
      Rect.fromLTWH(0, base - 70, size.width, 70),
      mist,
    );

    // Battlements on the main tower.
    final merlon = Paint()..color = const Color(0xFF221A2A);
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * 0.14 + i * 8, base - 70, 4, 8),
        merlon,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
