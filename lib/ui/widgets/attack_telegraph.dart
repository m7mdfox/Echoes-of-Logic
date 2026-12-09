import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shows the authored warning before projectiles enter the Dodge Box.
///
/// The widget owns only the warning interval. Combat phases and simulation stay
/// in the domain/controller layers.
class AttackTelegraph extends StatefulWidget {
  const AttackTelegraph({
    super.key,
    this.duration = const Duration(milliseconds: 500),
    this.onComplete,
  });

  static const Duration warningDuration = Duration(milliseconds: 500);

  final Duration duration;
  final VoidCallback? onComplete;

  @override
  State<AttackTelegraph> createState() => _AttackTelegraphState();
}

class _AttackTelegraphState extends State<AttackTelegraph> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) {
        widget.onComplete?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: DecoratedBox(
          key: const Key('enemy-attack-telegraph'),
          decoration: BoxDecoration(
            color: const Color(0xFF3A1212).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFFF5A5A), width: 2),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x99FF3B3B), blurRadius: 18),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            child: Text(
              'INCOMING ATTACK!',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.parchment,
                fontWeight: FontWeight.w700,
                letterSpacing: 3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
