import 'package:flutter/material.dart';

import '../app.dart';
import '../models/player.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/player_avatar.dart';
import 'game_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final TextEditingController _name = TextEditingController();
  Role _role = Role.faithful;
  bool _starting = false;
  late final List<Player> _cast;

  @override
  void initState() {
    super.initState();
    _cast = buildAiPlayers();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final controller = GameScope.of(context).controller;
    setState(() => _starting = true);
    await controller.newGame(name: _name.text, role: _role);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Before the castle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text(
              'Your name',
              style: CastleText.label,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 18,
              style: CastleText.body,
              decoration: const InputDecoration(
                hintText: 'What should they call you?',
                counterText: '',
              ),
            ),
            const SizedBox(height: 20),
            Text('Your side', style: CastleText.label),
            const SizedBox(height: 8),
            _SideCard(
              title: 'Faithful',
              detail:
                  'You do not know who the Traitors are. Find them, and banish '
                  'them all before the end.',
              count: '2 AI Traitors. 7 AI Faithful.',
              icon: Icons.light_mode_outlined,
              selected: _role == Role.faithful,
              accent: CastleColors.goldSoft,
              onTap: () => setState(() => _role = Role.faithful),
            ),
            const SizedBox(height: 10),
            _SideCard(
              title: 'Traitor',
              detail:
                  'You wear the cloak. Lie at the table, choose a murder each '
                  'night, and keep the pot.',
              count: '1 AI Traitor with you. 8 AI Faithful.',
              icon: Icons.dark_mode_outlined,
              selected: _role == Role.traitor,
              accent: CastleColors.traitorRed,
              onTap: () => setState(() => _role = Role.traitor),
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Text('The cast', style: CastleText.label),
                const Spacer(),
                Text('9 players', style: CastleText.small),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'These nine will sit with you. Each one has a temper and a vote.',
              style: CastleText.small,
            ),
            const SizedBox(height: 10),
            ..._cast.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PlayerCard(
                  player: p,
                  subtitle: '${p.shortDescription} - ${p.personality}',
                ),
              ),
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Enter the castle',
              icon: Icons.castle,
              busy: _starting,
              onPressed: _starting ? null : _start,
            ),
          ],
        ),
      ),
    );
  }
}

class _SideCard extends StatelessWidget {
  const _SideCard({
    required this.title,
    required this.detail,
    required this.count,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String detail;
  final String count;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? CastleColors.surfaceHigh : CastleColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : CastleColors.line,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accent, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CastleText.title.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(detail, style: CastleText.body.copyWith(fontSize: 14.5)),
                    const SizedBox(height: 6),
                    Text(
                      count,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, color: accent, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
