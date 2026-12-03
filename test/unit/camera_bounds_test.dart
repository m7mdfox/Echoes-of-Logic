import 'package:echoes_of_logic/game/camera/camera_bounds_behavior.dart';
import 'package:echoes_of_logic/game/world/world_bounds.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final world = WorldBounds.centered(width: 1200, height: 900);
  final clamp = CameraClamp(worldBounds: world);
  final viewport = Vector2(800, 600);

  group('CameraClamp edges', () {
    test('leaves a camera inside the world unchanged', () {
      final result = clamp.clampCenter(
        center: Vector2(100, -50),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(result.x, closeTo(100, 1e-9));
      expect(result.y, closeTo(-50, 1e-9));
    });

    test('clamps at the left edge', () {
      final result = clamp.clampCenter(
        center: Vector2(-1000, 0),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(result.x, closeTo(-400, 1e-9));
      expect(result.y, closeTo(0, 1e-9));
    });

    test('clamps at the right edge', () {
      final result = clamp.clampCenter(
        center: Vector2(1000, 0),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(result.x, closeTo(400, 1e-9));
      expect(result.y, closeTo(0, 1e-9));
    });

    test('clamps at the top edge', () {
      final result = clamp.clampCenter(
        center: Vector2(0, -1000),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(result.x, closeTo(0, 1e-9));
      expect(result.y, closeTo(-300, 1e-9));
    });

    test('clamps at the bottom edge', () {
      final result = clamp.clampCenter(
        center: Vector2(0, 1000),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(result.x, closeTo(0, 1e-9));
      expect(result.y, closeTo(300, 1e-9));
    });
  });

  group('CameraClamp zoom awareness', () {
    test('uses a tighter clamp at zoom 1 than at zoom 2', () {
      final zoomedOut = clamp.clampCenter(
        center: Vector2(1000, 0),
        viewportSize: viewport,
        zoom: 1,
      );
      final zoomedIn = clamp.clampCenter(
        center: Vector2(1000, 0),
        viewportSize: viewport,
        zoom: 2,
      );

      expect(zoomedOut.x, closeTo(200, 1e-9));
      expect(zoomedIn.x, closeTo(400, 1e-9));
    });

    test(
      'centers the camera when the zoomed-out view is larger than the world',
      () {
        final result = clamp.clampCenter(
          center: Vector2(1000, 1000),
          viewportSize: viewport,
          zoom: 0.5,
        );

        expect(result.x, closeTo(0, 1e-9));
        expect(result.y, closeTo(0, 1e-9));
      },
    );
  });

  group('CameraClamp small world', () {
    test('centers the camera when the world is smaller than the viewport', () {
      final smallWorld = WorldBounds.centered(width: 200, height: 100);
      final smallClamp = CameraClamp(worldBounds: smallWorld);

      final result = smallClamp.clampCenter(
        center: Vector2(1000, -1000),
        viewportSize: viewport,
        zoom: 1,
      );

      expect(result.x, closeTo(0, 1e-9));
      expect(result.y, closeTo(0, 1e-9));
    });

    test('centers the camera when zoom makes the world smaller', () {
      final smallWorld = WorldBounds.centered(width: 200, height: 100);
      final smallClamp = CameraClamp(worldBounds: smallWorld);

      final result = smallClamp.clampCenter(
        center: Vector2(-500, 500),
        viewportSize: viewport,
        zoom: 4,
      );

      expect(result.x, closeTo(0, 1e-9));
      expect(result.y, closeTo(0, 1e-9));
    });
  });

  group('CameraClamp invalid input', () {
    test('returns the requested center for an invalid zoom', () {
      final result = clamp.clampCenter(
        center: Vector2(10, 20),
        viewportSize: viewport,
        zoom: 0,
      );

      expect(result.x, closeTo(10, 1e-9));
      expect(result.y, closeTo(20, 1e-9));
    });
  });
}
