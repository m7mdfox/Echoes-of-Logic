import 'dart:ui' as ui;

import '../../features/exploration/domain/world_definition.dart';

/// A scene definition together with its decoded map artwork.
///
/// Ownership of [mapImage] transfers to the receiver: whoever obtains a
/// [LoadedScene] must either hand the image to the engine or dispose it.
final class LoadedScene {
  const LoadedScene({required this.definition, this.mapImage});

  final WorldDefinition definition;

  /// Optional decoded map art. `null` means the engine uses its procedural
  /// placeholder backdrop for this scene.
  final ui.Image? mapImage;
}

/// Game-facing contract for loading a scene the engine switches to.
///
/// The interface lives in the game layer, like `MapImageLoader`, so the engine
/// never depends on repositories, bundles or asset paths. Implementations live
/// in the composition layer.
abstract interface class SceneLoader {
  /// Loads the scene identified by [worldId].
  ///
  /// Throws a content failure when the scene is unknown or its content cannot
  /// be read or decoded.
  Future<LoadedScene> loadScene(String worldId);
}
