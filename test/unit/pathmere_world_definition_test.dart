import 'dart:io';

import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pathmere village world definition', () {
    test('parses the authored JSON with 1600x1200 bounds and clear spawns', () {
      final file = File('assets/maps/regions/pathmere/pathmere_village_1.json');
      final source = file.readAsStringSync();
      const codec = WorldDefinitionJsonCodec();
      final definition = codec.decode(source);

      expect(definition.id, 'pathmere_village_1');
      expect(definition.bounds.width, closeTo(1600, 1e-9));
      expect(definition.bounds.height, closeTo(1200, 1e-9));
      expect(
        definition.backgroundImageAsset,
        'assets/maps/regions/pathmere/Village_1.png',
      );

      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y),
        isFalse,
      );
      // Turin trailing spawn sits behind the protagonist.
      final turinX = definition.spawnPoint.x;
      final turinY = definition.spawnPoint.y - 48;
      expect(inAnySolid(turinX, turinY), isFalse);
    });
  });
}
