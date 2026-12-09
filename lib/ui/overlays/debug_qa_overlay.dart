import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Compact QA console available only in debug builds.
class DebugQaOverlay extends StatefulWidget {
  const DebugQaOverlay({
    super.key,
    required this.invincible,
    required this.message,
    required this.onToggleInvincible,
    required this.onRun,
    required this.onWarp,
    required this.onClose,
  });

  final bool invincible;
  final String? message;
  final ValueChanged<bool> onToggleInvincible;
  final ValueChanged<String> onRun;
  final ValueChanged<String> onWarp;
  final VoidCallback onClose;

  @override
  State<DebugQaOverlay> createState() => _DebugQaOverlayState();
}

class _DebugQaOverlayState extends State<DebugQaOverlay> {
  final TextEditingController _command = TextEditingController();

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  void _run() {
    widget.onRun(_command.text);
    _command.clear();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 112, left: 12),
          child: Material(
            key: const Key('debug-qa-overlay'),
            color: AppColors.deepSlate.withValues(alpha: 0.97),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: Color(0xFF4CAF50)),
            ),
            child: SizedBox(
              width: 360,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'QA DEBUG',
                            style: textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF7DE8A0),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('debug-qa-close'),
                          onPressed: widget.onClose,
                          icon: const Icon(Icons.close, size: 16),
                          color: AppColors.mist,
                        ),
                      ],
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('debug-qa-input'),
                            controller: _command,
                            onSubmitted: (_) => _run(),
                            style: const TextStyle(fontSize: 12),
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '/give logic_tonic',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('debug-qa-run'),
                          onPressed: _run,
                          child: const Text('RUN'),
                        ),
                      ],
                    ),
                    if (widget.message != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        widget.message!,
                        key: const Key('debug-qa-message'),
                        style: textTheme.bodySmall,
                      ),
                    ],
                    SwitchListTile(
                      key: const Key('debug-invincibility-toggle'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'INVINCIBILITY',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.parchment,
                        ),
                      ),
                      value: widget.invincible,
                      onChanged: widget.onToggleInvincible,
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final region in <String>[
                          'pathmere_village_1',
                          'pathmere_village_2',
                          'asters_house',
                        ])
                          OutlinedButton(
                            key: Key('debug-warp-$region'),
                            onPressed: () => widget.onWarp(region),
                            child: Text(
                              region,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
