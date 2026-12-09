import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers/game_providers.dart';
import 'services/assets/enemy_art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Echoes of Logic is a landscape-only game on phones and tablets.
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Battle art is decoded while the opening sequence plays, so the first battle
  // shows the protagonist's battle idle and the enemy sprite on its first frame
  // instead of after a load. Neither preload blocks launch, and failures are
  // ignored here: the battle route reports and degrades on its own.
  final container = ProviderContainer();
  container
      .read(characterAnimationResourcesCacheProvider)
      .preload('protagonist');
  for (final enemyId in <String>['watercooler', 'pathmere_boss']) {
    unawaited(
      sharedEnemyArt(
        enemyId,
      ).then<void>((art) => art.dispose(), onError: (Object _) {}),
    );
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const EchoesOfLogicApp(),
    ),
  );
}
