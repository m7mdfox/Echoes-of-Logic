import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_routes.dart';
import '../theme/app_theme.dart';

/// Landing screen: the entry point into the overworld.
///
/// It proves theming, Riverpod bootstrapping and GoRouter navigation, and its
/// single action routes into the game screen, which loads Pathmere Village. It
/// owns no gameplay state.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
              FilledButton.icon(
                onPressed: () => context.go(AppRoutes.game),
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
}
