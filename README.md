# Traitor

A text-first hidden role game for Android. You arrive at a castle with nine
AI players. Some of you are secretly Traitors.

This is a fan game. It is not linked to the TV show, and it uses no real
contestants.

## What is in the game

- **Ten players.** You plus nine invented players, each with a name, an age, a
  job, a one-line personality and a speaking style.
- **Choose your side.** Play as a Faithful (two AI Traitors) or as a Traitor
  (one AI partner, eight Faithful).
- **A day has a shape.** Breakfast, a mission for the pot (some missions win a
  shield), the Round Table, then the night.
- **Missions** pay into the prize pot. A shield stops a murder for that night,
  but not a banishment. You can keep it secret or tell the group.
- **The Round Table.** Everyone speaks, you vote with a reason, the votes are
  revealed one by one with the spoken reason. Most votes is banished and reveals
  their side. A tie goes to a run-off. A second tie is settled at random.
- **The night.** Traitors meet in the tower and choose one Faithful to murder.
  The castle finds out at breakfast, when someone does not arrive.
- **Recruitment.** When one Traitor is left, they can offer a Faithful a cloak
  instead of murdering. A Faithful can refuse, unless it is an ultimatum.
- **The finale.** The group votes to banish again or end the game. Any Traitor
  still in the game at the end takes the whole pot.
- **Saves.** The run saves after every step. Continue it from the home screen.

## The AI players

Two brains:

1. **On-device model.** Gemma 3 1B (`flutter_gemma`, `.task` model) writes the
   speeches, votes, tower talk and breakfast reactions as small JSON objects.
   The model is downloaded once from the model screen (about 530 MB) and then
   runs offline.
2. **Fast brain.** A built-in rule engine with trust and suspicion numbers. It
   lies, deflects, gangs up and defends itself. It takes over when the model is
   missing, still downloading, too slow, or switched off.

The model is never required. A table gets a short time budget for model calls;
when it runs out, the fast brain finishes the table so the game never freezes.

## Build

```bash
flutter pub get
flutter test
flutter build apk --split-per-abi --release
```

The release build is signed with the debug key, on purpose: it is a personal
build. `applicationId` is `com.traitor.app`, `minSdk` 24, `targetSdk` 36,
portrait only.

GitHub Actions builds the APKs on every push to `main` and publishes them to
the `latest-apk` release.

## Layout

```
lib/
  engine/game_engine.dart     rules: votes, ties, shields, murder, recruitment,
                              endgame, win conditions (pure Dart, tested)
  game/game_controller.dart   turn flow, AI pacing, save and load
  ai/heuristic_brain.dart     the fast brain
  ai/llm_brain.dart           JSON prompts for the on-device model
  ai/model_manager.dart       download, progress, load, one-shot generation
  models/                     players, cast, missions, log entries
  screens/                    home, setup, model, game, round table, night, finale
  widgets/                    castle header, journal, avatars, vote picker
test/
  engine_test.dart            rules, votes, ties, shields, recruitment, wins
  brain_test.dart             the fast brain's choices
  game_flow_test.dart         whole runs played to the end
```
