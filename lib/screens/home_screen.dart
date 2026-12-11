import 'package:flutter/material.dart';

import '../ai/model_manager.dart';
import '../app.dart';
import '../models/player.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/castle_header.dart';
import 'game_screen.dart';
import 'model_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool? _hasSave;

  @override
  void initState() {
    super.initState();
    // The inherited GameScope is not ready during initState.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final has = await GameScope.of(context).controller.hasSave();
    if (mounted) setState(() => _hasSave = has);
  }

  Future<void> _continue() async {
    final controller = GameScope.of(context).controller;
    final ok = await controller.loadSaved();
    if (!mounted) return;
    if (!ok) {
      setState(() => _hasSave = false);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final models = GameScope.of(context).models;
    return Scaffold(
      body: Column(
        children: [
          const CastleHeader(
            title: 'A castle. Ten players. Two sides.',
            subtitle: 'Traitor',
            height: 150,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ten people arrive as Faithful. Before the first night, '
                      'some of them become Traitors.',
                      style: CastleText.body.copyWith(
                        fontSize: 16.5,
                        color: CastleColors.parchment,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Talk at the Round Table. Vote in secret. '
                      'Win the shields. Sleep with one eye open.',
                      style: CastleText.small,
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'New run',
                      icon: Icons.castle_outlined,
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SetupScreen(),
                          ),
                        );
                        _check();
                      },
                    ),
                    if (_hasSave == true) ...[
                      const SizedBox(height: 10),
                      GhostButton(
                        label: 'Continue your run',
                        icon: Icons.play_arrow,
                        onPressed: _continue,
                      ),
                    ],
                    const SizedBox(height: 26),
                    AnimatedBuilder(
                      animation: models,
                      builder: (context, _) {
                        final ready = models.state == ModelState.ready;
                        return Material(
                          color: CastleColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ModelScreen(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: CastleColors.line),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    ready ? Icons.memory : Icons.download,
                                    color: ready
                                        ? CastleColors.goldSoft
                                        : CastleColors.muted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'On-device AI players',
                                          style: CastleText.body.copyWith(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _statusText(models.state, models.progress),
                                          style: CastleText.small
                                              .copyWith(fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right,
                                      color: CastleColors.muted),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        const Icon(Icons.groups_outlined,
                            size: 16, color: CastleColors.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nine AI players, each with a name, an age, a job '
                            'and a temper. No real contestants are used.',
                            style: CastleText.small.copyWith(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.smartphone,
                            size: 16, color: CastleColors.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'The fast brain works offline with no download. '
                            'The Gemma model makes the talk richer.',
                            style: CastleText.small.copyWith(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    Center(
                      child: Text(
                        'A fan game. Not linked to the TV show.',
                        style: CastleText.small.copyWith(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _statusText(ModelState state, int progress) {
    switch (state) {
      case ModelState.ready:
        return 'Model installed. Ready to play.';
      case ModelState.downloading:
        return 'Downloading: $progress%';
      case ModelState.loading:
        return 'Loading the model into memory...';
      case ModelState.error:
        return 'Model problem. The fast brain will play.';
      case ModelState.missing:
        return 'No model yet. Tap to download, or play with the fast brain.';
      case ModelState.unknown:
        return 'Checking...';
    }
  }
}

/// Shared cast colour helper for the setup screen.
Color roleColour(Role role) => role == Role.traitor
    ? CastleColors.traitorRed
    : CastleColors.goldSoft;
