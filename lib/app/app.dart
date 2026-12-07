import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../ui/theme/app_theme.dart';
import 'providers/app_providers.dart';

/// Root widget of Echoes of Logic.
///
/// Owns application-wide configuration: theme, navigation and the Riverpod
/// scope that is installed by `main.dart`.
class EchoesOfLogicApp extends ConsumerWidget {
  const EchoesOfLogicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    unawaited(ref.read(openingSoundtrackProvider).start());
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
