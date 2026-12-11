import 'package:flutter/material.dart';

import '../ai/model_manager.dart';
import '../app.dart';
import '../theme.dart';
import '../widgets/buttons.dart';

class ModelScreen extends StatefulWidget {
  const ModelScreen({super.key});

  @override
  State<ModelScreen> createState() => _ModelScreenState();
}

class _ModelScreenState extends State<ModelScreen> {
  final TextEditingController _url = TextEditingController();
  final TextEditingController _token = TextEditingController();
  bool _advanced = false;

  @override
  void initState() {
    super.initState();
    _url.text = ModelManager.modelUrl;
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final models = GameScope.of(context).models;
    return Scaffold(
      appBar: AppBar(title: const Text('On-device AI')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: models,
          builder: (context, _) {
            final downloading = models.state == ModelState.downloading;
            final ready = models.state == ModelState.ready;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Text(
                  'The AI players can think with a small language model that '
                  'runs on this phone. Nothing leaves the phone.',
                  style: CastleText.body,
                ),
                const SizedBox(height: 8),
                Text(
                  'Gemma 3 1B. About 530 MB. Download it once on Wi-Fi. '
                  'After that the game works with no internet.',
                  style: CastleText.small,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: CastleColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: CastleColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            ready ? Icons.check_circle : Icons.memory,
                            color: ready
                                ? CastleColors.goldSoft
                                : CastleColors.muted,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusTitle(models),
                              style: CastleText.body
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      if (downloading) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: models.progress / 100,
                            minHeight: 8,
                            backgroundColor: CastleColors.surfaceHigh,
                            color: CastleColors.gold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${models.progress}%',
                          style: CastleText.small,
                        ),
                      ],
                      if (models.error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          models.error!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: CastleText.small
                              .copyWith(color: CastleColors.traitorRed),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (!ready && !downloading)
                  PrimaryButton(
                    label: 'Download the model',
                    icon: Icons.download,
                    onPressed: () => models.download(
                      url: _url.text.trim().isEmpty ? null : _url.text.trim(),
                      token: _token.text.trim().isEmpty
                          ? null
                          : _token.text.trim(),
                    ),
                  ),
                if (downloading)
                  GhostButton(
                    label: 'Downloading. You can skip and play now.',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                if (ready)
                  PrimaryButton(
                    label: 'Done',
                    icon: Icons.check,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                const SizedBox(height: 10),
                if (!ready)
                  GhostButton(
                    label: 'Skip for now',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                const SizedBox(height: 22),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: models.useLlm,
                  activeThumbColor: CastleColors.gold,
                  onChanged: (v) => models.setUseLlm(v),
                  title: Text('Use the model when it is ready',
                      style: CastleText.body.copyWith(fontSize: 15)),
                  subtitle: Text(
                    models.degraded
                        ? 'The model was too slow, so the fast brain took over. '
                            'Switch off and on to try again.'
                        : 'If the model is slow or missing, the fast brain plays instead.',
                    style: CastleText.small.copyWith(fontSize: 12.5),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'The game always works. With no model, the AI players use a '
                  'built-in brain with trust and suspicion. They still lie, '
                  'deflect and gang up.',
                  style: CastleText.small.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => setState(() => _advanced = !_advanced),
                  icon: Icon(_advanced ? Icons.expand_less : Icons.expand_more,
                      size: 18),
                  label: Text(
                    _advanced ? 'Hide model options' : 'Model options',
                    style: CastleText.small,
                  ),
                ),
                if (_advanced) ...[
                  const SizedBox(height: 8),
                  Text('Model URL', style: CastleText.label),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _url,
                    style: CastleText.small.copyWith(fontSize: 13),
                    decoration: const InputDecoration(hintText: 'https://...'),
                  ),
                  const SizedBox(height: 12),
                  Text('Hugging Face token (optional)', style: CastleText.label),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _token,
                    obscureText: true,
                    style: CastleText.small.copyWith(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Only needed for a gated model',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'The default link is a public .task build of Gemma 3 1B. '
                    'If it stops working, use the gated model from '
                    'litert-community/Gemma3-1B-IT and paste a read token.',
                    style: CastleText.small.copyWith(fontSize: 12),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusTitle(ModelManager m) {
    switch (m.state) {
      case ModelState.ready:
        return 'Model installed';
      case ModelState.downloading:
        return 'Downloading the model';
      case ModelState.loading:
        return 'Loading the model';
      case ModelState.error:
        return 'The download failed';
      case ModelState.missing:
        return 'No model on this phone';
      case ModelState.unknown:
        return 'Checking the phone';
    }
  }
}
