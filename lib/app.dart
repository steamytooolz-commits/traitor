import 'package:flutter/material.dart';

import 'ai/heuristic_brain.dart';
import 'ai/llm_brain.dart';
import 'ai/model_manager.dart';
import 'game/game_controller.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

class TraitorApp extends StatefulWidget {
  const TraitorApp({super.key});

  @override
  State<TraitorApp> createState() => _TraitorAppState();
}

class _TraitorAppState extends State<TraitorApp> {
  late final ModelManager _models;
  late final GameController _controller;

  @override
  void initState() {
    super.initState();
    _models = ModelManager();
    final fast = HeuristicBrain();
    final llm = LlmBrain(models: _models, fallback: fast);
    _controller = GameController(
      models: _models,
      fastBrain: fast,
      llmBrain: llm,
    );
    _models.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    _models.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The scope sits above MaterialApp so pushed routes can reach it too.
    return GameScope(
      controller: _controller,
      models: _models,
      child: MaterialApp(
        title: 'Traitor',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeScreen(),
      ),
    );
  }
}

/// Small inherited holder. The screens listen to the controller directly.
class GameScope extends InheritedWidget {
  const GameScope({
    super.key,
    required this.controller,
    required this.models,
    required super.child,
  });

  final GameController controller;
  final ModelManager models;

  static GameScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'GameScope is missing above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(GameScope oldWidget) =>
      controller != oldWidget.controller || models != oldWidget.models;
}
