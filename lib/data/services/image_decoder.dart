import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:echoes_of_logic/core/errors/app_failure.dart';

/// Decodes encoded image bytes into a [ui.Image].
///
/// Separating decoding from byte I/O lets tests inject a fake decoder that
/// returns a synthetic image without touching the platform image pipeline.
abstract interface class ImageDecoder {
  /// Decodes [bytes] into a [ui.Image].
  ///
  /// Throws a [ContentFailure] with code `image_decode_failed` when the bytes
  /// cannot be decoded.
  Future<ui.Image> decode(Uint8List bytes);
}

/// [ImageDecoder] backed by Flutter's `dart:ui` image pipeline.
///
/// Uses [ui.ImageDescriptor.encoded] so that the buffer, descriptor and codec
/// are explicitly disposed in every success and failure path. Ownership of the
/// returned [ui.Image] transfers to the caller.
final class FlutterImageDecoder implements ImageDecoder {
  const FlutterImageDecoder();

  @override
  Future<ui.Image> decode(Uint8List bytes) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      codec = await descriptor.instantiateCodec();
      final frameInfo = await codec.getNextFrame();
      return frameInfo.image;
    } on Exception catch (error, stackTrace) {
      throw ContentFailure(
        'Image could not be decoded: $error',
        code: 'image_decode_failed',
        stackTrace: stackTrace,
      );
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
