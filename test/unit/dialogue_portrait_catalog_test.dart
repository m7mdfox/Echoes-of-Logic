import 'dart:ui' as ui;

import 'package:echoes_of_logic/features/dialogue/domain/dialogue_emotion.dart';
import 'package:echoes_of_logic/ui/portraits/portrait_catalog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String _turin = 'assets/images/characters/turin/animations/portraits';
const String _nia = 'assets/images/characters/nia/animation/Dialogue sprites';
const String _aster =
    'assets/images/characters/aster/animation/Dialogue sprites';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DialoguePortraitCatalog', () {
    test('uses the existing sprite for each available emotion', () {
      expect(
        DialoguePortraitCatalog.assetFor('Turin', DialogueEmotion.neutral),
        '$_turin/normal.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Turin', DialogueEmotion.angry),
        '$_turin/angry.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Nia', DialogueEmotion.surprised),
        '$_nia/amazed.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Nia', DialogueEmotion.happy),
        '$_nia/happy.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Aster', DialogueEmotion.sad),
        '$_aster/frown.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Aster', DialogueEmotion.surprised),
        '$_aster/open_mouth.png',
      );
    });

    test('falls back to the neutral sprite instead of inventing a face', () {
      expect(
        DialoguePortraitCatalog.assetFor('Turin', DialogueEmotion.surprised),
        '$_turin/normal.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Turin', DialogueEmotion.thinking),
        '$_turin/normal.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Nia', DialogueEmotion.angry),
        '$_nia/normal.png',
      );
      expect(
        DialoguePortraitCatalog.assetFor('Aster', DialogueEmotion.thinking),
        '$_aster/neutral.png',
      );
    });

    test('doubles Turin so his artwork matches the other portraits', () {
      expect(DialoguePortraitCatalog.displayScaleFor('Turin'), 2);
      expect(DialoguePortraitCatalog.displayScaleFor('Nia'), 1);
      expect(DialoguePortraitCatalog.displayScaleFor('Aster'), 1);
    });

    test('matches speaker names without case or surrounding spaces', () {
      expect(
        DialoguePortraitCatalog.assetFor('  nia ', DialogueEmotion.sad),
        '$_nia/sad.png',
      );
    });

    test('gives no portrait to signs, traders and other speakers', () {
      expect(DialoguePortraitCatalog.supports('Welcome Sign'), isFalse);
      expect(DialoguePortraitCatalog.supports('Pathmere Trader'), isFalse);
      expect(DialoguePortraitCatalog.supports('Rithm'), isFalse);
      expect(
        DialoguePortraitCatalog.assetFor('Welcome Sign', DialogueEmotion.happy),
        isNull,
      );
    });
  });

  group('existing portrait sprites', () {
    test(
      'every emotion resolves to a bundled sprite at its native size',
      () async {
        for (final character in DialoguePortraitCatalog.characters) {
          for (final emotion in DialogueEmotion.values) {
            final path = DialoguePortraitCatalog.assetFor(character, emotion)!;
            final data = await rootBundle.load(path);
            final codec = await ui.instantiateImageCodec(
              data.buffer.asUint8List(),
            );
            final frame = await codec.getNextFrame();
            final size = frame.image;
            expect(
              size.width,
              inInclusiveRange(52, 98),
              reason: '$path must keep its native width',
            );
            expect(
              size.height,
              inInclusiveRange(50, 98),
              reason: '$path must keep its native height',
            );
            if (character != 'Turin') {
              final pixels = await size.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              );
              final rgba = pixels!.buffer.asUint8List();
              expect(
                rgba[3],
                0,
                reason: '$path: top-left must stay transparent',
              );
            }
            size.dispose();
          }
        }
      },
    );
  });
}
