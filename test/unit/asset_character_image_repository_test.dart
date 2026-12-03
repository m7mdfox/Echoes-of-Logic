import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_frame.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

CharacterAtlasMetadata _atlas({int w = 16, int h = 16}) =>
    CharacterAtlasMetadata(
      imageWidth: w,
      imageHeight: h,
      frames: {
        'f': CharacterAtlasFrame(
          left: 0,
          top: 0,
          width: 4,
          height: 4,
          durationMs: 100,
        ),
      },
    );

CharacterAnimationSet _makeAnimationSet({
  required Map<String, CharacterAtlasMetadata> atlases,
}) {
  final bodyAnimations = <CharacterBodyAnimation>[];
  final facings = <CharacterFacing?>[
    CharacterFacing.down,
    CharacterFacing.left,
    CharacterFacing.right,
    CharacterFacing.up,
  ];
  var i = 0;
  for (final path in atlases.keys) {
    bodyAnimations.add(
      CharacterBodyAnimation(
        id: 'anim_$path',
        state: BodyAnimationState.idle,
        facing: facings[i % facings.length],
        atlasPath: path,
        frameKeys: const ['f'],
        loop: true,
      ),
    );
    i++;
  }
  final manifest = CharacterAnimationManifest(
    id: 'test',
    requirements: CharacterAnimationRequirements(),
    bodyAnimations: bodyAnimations,
  );
  return CharacterAnimationSet(manifest: manifest, atlases: atlases);
}

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakeAssetByteSource implements AssetByteSource {
  _FakeAssetByteSource(Map<String, Uint8List> assets)
    : _assets = Map.of(assets);

  final Map<String, Uint8List> _assets;
  final List<String> readPaths = <String>[];
  final Map<String, int> readCounts = <String, int>{};

  @override
  Future<Uint8List> readBytes(String assetPath) async {
    readPaths.add(assetPath);
    readCounts.update(assetPath, (c) => c + 1, ifAbsent: () => 1);
    final bytes = _assets[assetPath];
    if (bytes == null) {
      throw ContentFailure(
        'Asset "$assetPath" could not be read: missing',
        code: 'asset_unavailable',
      );
    }
    return bytes;
  }
}

class _FakeImageDecoder implements ImageDecoder {
  _FakeImageDecoder({this.imageWidth = 16, this.imageHeight = 16});

  final int imageWidth;
  final int imageHeight;
  int decodeCount = 0;

  @override
  Future<ui.Image> decode(Uint8List bytes) async {
    decodeCount++;
    final descriptor = ui.ImageDescriptor.raw(
      await ui.ImmutableBuffer.fromUint8List(
        Uint8List(imageWidth * imageHeight * 4),
      ),
      width: imageWidth,
      height: imageHeight,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    codec.dispose();
    descriptor.dispose();
    return frame.image;
  }
}

class _FailingDecoder implements ImageDecoder {
  _FailingDecoder(this.error);

  final Object error;

  @override
  Future<ui.Image> decode(Uint8List bytes) async {
    throw ContentFailure(
      'Image could not be decoded: $error',
      code: 'image_decode_failed',
    );
  }
}

class _DimensionMismatchDecoder implements ImageDecoder {
  _DimensionMismatchDecoder({required this.width, required this.height});

  final int width;
  final int height;

  @override
  Future<ui.Image> decode(Uint8List bytes) async {
    final descriptor = ui.ImageDescriptor.raw(
      await ui.ImmutableBuffer.fromUint8List(Uint8List(width * height * 4)),
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    codec.dispose();
    descriptor.dispose();
    return frame.image;
  }
}

class _ThrowOnSecondDecoder implements ImageDecoder {
  int _count = 0;
  final List<ui.Image> createdImages = <ui.Image>[];

  @override
  Future<ui.Image> decode(Uint8List bytes) async {
    _count++;
    if (_count == 2) {
      throw ContentFailure('fail', code: 'image_decode_failed');
    }
    final descriptor = ui.ImageDescriptor.raw(
      await ui.ImmutableBuffer.fromUint8List(Uint8List(16 * 16 * 4)),
      width: 16,
      height: 16,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    codec.dispose();
    descriptor.dispose();
    createdImages.add(frame.image);
    return frame.image;
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('PNG path derivation', () {
    test('derives .png from .json path', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/a/b.json': atlas});
      final source = _FakeAssetByteSource({'assets/a/b.png': Uint8List(0)});
      final decoder = _FakeImageDecoder(imageWidth: 16, imageHeight: 16);
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      expect(source.readPaths, contains('assets/a/b.png'));
      expect(result.images.keys, contains('assets/a/b.json'));
      result.dispose();
    });

    test('rejects atlas path not ending in .json', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/a/b.txt': atlas});
      final source = _FakeAssetByteSource({});
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      await expectLater(
        repo.loadImageSet(set),
        throwsA(
          isA<ContentFailure>().having(
            (f) => f.code,
            'code',
            'invalid_asset_path',
          ),
        ),
      );
    });
  });

  group('successful loading', () {
    test('loads images with correct dimensions', () async {
      final atlas = _atlas(w: 16, h: 16);
      final set = _makeAnimationSet(atlases: {'assets/x.json': atlas});
      final source = _FakeAssetByteSource({'assets/x.png': Uint8List(0)});
      final decoder = _FakeImageDecoder(imageWidth: 16, imageHeight: 16);
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      expect(result.length, 1);
      final img = result.imageFor('assets/x.json');
      expect(img.width, 16);
      expect(img.height, 16);
      result.dispose();
    });

    test('decodes each unique path once', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(
        atlases: {'assets/a.json': atlas, 'assets/b.json': atlas},
      );
      final source = _FakeAssetByteSource({
        'assets/a.png': Uint8List(0),
        'assets/b.png': Uint8List(0),
      });
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      expect(decoder.decodeCount, 2);
      expect(source.readCounts['assets/a.png'], 1);
      expect(source.readCounts['assets/b.png'], 1);
      result.dispose();
    });
  });

  group('missing PNG', () {
    test('propagates asset_unavailable with PNG path', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/m.json': atlas});
      final source = _FakeAssetByteSource({});
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      await expectLater(
        repo.loadImageSet(set),
        throwsA(
          isA<ContentFailure>()
              .having((f) => f.code, 'code', 'asset_unavailable')
              .having((f) => f.message, 'message', contains('assets/m.png')),
        ),
      );
    });
  });

  group('undecodable image', () {
    test('maps decoder failure to image_decode_failed', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/d.json': atlas});
      final source = _FakeAssetByteSource({'assets/d.png': Uint8List(0)});
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: _FailingDecoder(Exception('bad bytes')),
      );

      await expectLater(
        repo.loadImageSet(set),
        throwsA(
          isA<ContentFailure>()
              .having((f) => f.code, 'code', 'image_decode_failed')
              .having((f) => f.message, 'message', contains('assets/d.png')),
        ),
      );
    });
  });

  group('dimension mismatch', () {
    test('produces image_dimension_mismatch with both dimensions', () async {
      final atlas = _atlas(w: 16, h: 16);
      final set = _makeAnimationSet(atlases: {'assets/dm.json': atlas});
      final source = _FakeAssetByteSource({'assets/dm.png': Uint8List(0)});
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: _DimensionMismatchDecoder(width: 8, height: 8),
      );

      await expectLater(
        repo.loadImageSet(set),
        throwsA(
          isA<ContentFailure>()
              .having((f) => f.code, 'code', 'image_dimension_mismatch')
              .having((f) => f.message, 'message', contains('8x8'))
              .having((f) => f.message, 'message', contains('16x16')),
        ),
      );
    });
  });

  group('partial failure cleanup', () {
    test('propagates failure when second image fails', () async {
      final atlas = _atlas();
      final bodyAnimations = <CharacterBodyAnimation>[
        CharacterBodyAnimation(
          id: 'first',
          state: BodyAnimationState.idle,
          facing: CharacterFacing.down,
          atlasPath: 'assets/first.json',
          frameKeys: const ['f'],
        ),
        CharacterBodyAnimation(
          id: 'second',
          state: BodyAnimationState.idle,
          facing: CharacterFacing.up,
          atlasPath: 'assets/second.json',
          frameKeys: const ['f'],
        ),
      ];
      final manifest = CharacterAnimationManifest(
        id: 'test',
        requirements: CharacterAnimationRequirements(),
        bodyAnimations: bodyAnimations,
      );
      final set = CharacterAnimationSet(
        manifest: manifest,
        atlases: {'assets/first.json': atlas, 'assets/second.json': atlas},
      );
      final source = _FakeAssetByteSource({
        'assets/first.png': Uint8List(0),
        'assets/second.png': Uint8List(0),
      });
      final decoder = _ThrowOnSecondDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      await expectLater(repo.loadImageSet(set), throwsA(isA<ContentFailure>()));

      // Verify that the image decoded before the failure was actually disposed.
      expect(decoder.createdImages, hasLength(1));
      expect(decoder.createdImages.single.debugDisposed, isTrue);
    });
  });

  group('image set', () {
    test('exposes unmodifiable map', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/u.json': atlas});
      final source = _FakeAssetByteSource({'assets/u.png': Uint8List(0)});
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      expect(
        () => result.images['x'] = result.images.values.first,
        throwsUnsupportedError,
      );
      result.dispose();
    });

    test('rejects mismatched keys in constructor', () {
      expect(
        () => CharacterImageSet(
          images: <String, ui.Image>{},
          expectedPaths: {'assets/x.json'},
        ),
        throwsArgumentError,
      );
    });

    test('idempotent dispose', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/d.json': atlas});
      final source = _FakeAssetByteSource({'assets/d.png': Uint8List(0)});
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      result.dispose();
      result.dispose(); // should not throw
      expect(result.isDisposed, isTrue);
    });

    test('access after disposal throws StateError', () async {
      final atlas = _atlas();
      final set = _makeAnimationSet(atlases: {'assets/a.json': atlas});
      final source = _FakeAssetByteSource({'assets/a.png': Uint8List(0)});
      final decoder = _FakeImageDecoder();
      final repo = AssetCharacterImageRepository(
        byteSource: source,
        imageDecoder: decoder,
      );

      final result = await repo.loadImageSet(set);
      result.dispose();
      expect(() => result.imageFor('assets/a.json'), throwsStateError);
    });
  });
}
