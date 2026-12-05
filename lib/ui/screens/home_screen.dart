import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_routes.dart';
import '../../features/save/application/save_controller.dart';
import '../theme/app_theme.dart';

/// Landing screen: the entry point into the overworld.
///
/// It proves theming, Riverpod bootstrapping and GoRouter navigation, and its
/// actions route into the game screen, which loads Pathmere Village. When a
/// local save exists it offers CONTINUE above the new-game entry; it owns no
/// gameplay state itself.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final hasSave = ref.watch(hasSaveProvider).value ?? false;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Spacer(flex: 2),
              Text(
                AppConstants.appName.toUpperCase(),
                textAlign: TextAlign.center,
                style: textTheme.displayLarge,
              ),
              const SizedBox(height: 16),
              Text(
                AppConstants.tagline,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                AppConstants.phaseLabel,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
              const Spacer(flex: 2),
              if (hasSave) ...<Widget>[
                FilledButton.icon(
                  key: const Key('continue-button'),
                  onPressed: () => _continue(context, ref),
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('CONTINUE'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('enter-pathmere-button'),
                  onPressed: () => _startNewGame(context, ref),
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: const Text('ENTER PATHMERE'),
                ),
              ] else
                FilledButton.icon(
                  key: const Key('enter-pathmere-button'),
                  onPressed: () => _startNewGame(context, ref),
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: const Text('ENTER PATHMERE'),
                ),
              const SizedBox(height: 14),
              Text(
                'Explore Pathmere Village and uncover the secrets of the '
                'World of Computing.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.mist.withValues(alpha: 0.6),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _continue(BuildContext context, WidgetRef ref) async {
    final restored = await ref
        .read(saveControllerProvider.notifier)
        .prepareContinue();
    if (!context.mounted) {
      return;
    }
    if (restored) {
      context.go(AppRoutes.game);
      return;
    }
    final status = ref.read(saveControllerProvider);
    if (status.phase == SavePhase.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(status.message ?? 'The save could not be read.'),
        ),
      );
    }
  }

  Future<void> _startNewGame(BuildContext context, WidgetRef ref) async {
    await ref.read(saveControllerProvider.notifier).startNewGame();
    if (!context.mounted) {
      return;
    }
    context.go(AppRoutes.game);
  }
}
