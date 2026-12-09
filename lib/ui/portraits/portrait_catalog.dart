import 'dart:ui';

import '../../features/dialogue/domain/dialogue_emotion.dart';

/// Maps the three portrait characters to their existing dialogue sprites.
///
/// Every path below is an asset that already ships with the project. The
/// catalogue never invents art: when a character has no sprite for an emotion,
/// the neutral sprite is used instead. Speaker names match the `speaker` values
/// in the dialogue content and are compared without case or surrounding spaces.
abstract final class DialoguePortraitCatalog {
  /// Characters with portrait art, in story order.
  static const List<String> characters = <String>['Turin', 'Nia', 'Aster'];

  static const String _turin =
      'assets/images/characters/turin/animations/portraits';
  static const String _nia =
      'assets/images/characters/nia/animation/Dialogue sprites';
  static const String _aster =
      'assets/images/characters/aster/animation/Dialogue sprites';

  /// Existing sprite for each emotion a character actually has.
  ///
  /// Missing emotions are absent on purpose; [assetFor] falls back to the
  /// character's neutral sprite rather than generating a new face.
  static const Map<String, Map<DialogueEmotion, String>> _assets =
      <String, Map<DialogueEmotion, String>>{
        'turin': <DialogueEmotion, String>{
          DialogueEmotion.neutral: '$_turin/normal.png',
          DialogueEmotion.happy: '$_turin/happy.png',
          DialogueEmotion.sad: '$_turin/sad.png',
          DialogueEmotion.angry: '$_turin/angry.png',
          DialogueEmotion.worried: '$_turin/worried.png',
        },
        'nia': <DialogueEmotion, String>{
          DialogueEmotion.neutral: '$_nia/normal.png',
          DialogueEmotion.happy: '$_nia/happy.png',
          DialogueEmotion.sad: '$_nia/sad.png',
          DialogueEmotion.surprised: '$_nia/amazed.png',
          DialogueEmotion.worried: '$_nia/sad.png',
        },
        'aster': <DialogueEmotion, String>{
          DialogueEmotion.neutral: '$_aster/neutral.png',
          DialogueEmotion.happy: '$_aster/happy.png',
          DialogueEmotion.sad: '$_aster/frown.png',
          DialogueEmotion.surprised: '$_aster/open_mouth.png',
          DialogueEmotion.worried: '$_aster/frown.png',
        },
      };

  /// Asset path of [emotion] for [speaker], or `null` when the speaker has no
  /// portrait. A missing character means "no portrait": the dialogue box shows
  /// only text, so signs, traders and the guardian never get a wrong face.
  static String? assetFor(String speaker, DialogueEmotion emotion) {
    final sprites = _assets[speaker.trim().toLowerCase()];
    if (sprites == null) {
      return null;
    }
    return sprites[emotion] ?? sprites[DialogueEmotion.neutral];
  }

  /// Whether [speaker] has portrait art at all.
  static bool supports(String speaker) =>
      _assets.containsKey(speaker.trim().toLowerCase());

  /// Native pixel size of [speaker]'s sprites, or `null` without a portrait.
  ///
  /// The sizes differ because the existing art does: Turin's portraits are
  /// 53x50, Nia's 98x98 and Aster's 97x98.
  static Size? nativeSizeFor(String speaker) {
    return switch (speaker.trim().toLowerCase()) {
      'turin' => const Size(53, 50),
      'nia' => const Size(98, 98),
      'aster' => const Size(97, 98),
      _ => null,
    };
  }

  /// Whole-number display scale that gives every portrait the same visible
  /// height as Nia's 96-pixel artwork.
  ///
  /// Turin's art is drawn at half the resolution of the other two, so it is
  /// doubled. Nia and Aster already share the same 96x96 visible artwork and
  /// stay at 1x. Whole numbers keep every source pixel square.
  static double displayScaleFor(String speaker) {
    return switch (speaker.trim().toLowerCase()) {
      'turin' => 2,
      _ => 1,
    };
  }
}
