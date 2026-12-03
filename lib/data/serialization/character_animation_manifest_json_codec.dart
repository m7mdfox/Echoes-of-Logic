import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_requirement.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/characters/domain/character_portrait.dart';
import 'package:echoes_of_logic/features/characters/domain/character_reaction.dart';

/// Decodes schema version 1 character animation manifest JSON.
///
/// The codec validates only the JSON shape and translates domain
/// [ArgumentError]s into path-specific [ContentFailure]s. Playback order comes
/// from the manifest's `frames` arrays; frame names and atlas order are never
/// used to infer it. Frame existence is checked separately against atlas
/// metadata by `CharacterAnimationValidator`.
final class CharacterAnimationManifestJsonCodec {
  const CharacterAnimationManifestJsonCodec();

  /// The only manifest schema version this codec understands.
  static const int supportedSchemaVersion = 1;

  static const List<String> _rootFields = <String>[
    'schemaVersion',
    'id',
    'requirements',
    'bodyAnimations',
    'reactions',
    'portraits',
  ];
  static const List<String> _requirementsFields = <String>[
    'bodyStates',
    'reactions',
    'portraits',
  ];
  static const List<String> _bodyStateRequirementFields = <String>[
    'state',
    'facings',
  ];
  static const List<String> _bodyAnimationFields = <String>[
    'id',
    'state',
    'facing',
    'atlas',
    'frames',
    'loop',
  ];
  static const List<String> _reactionFields = <String>[
    'id',
    'atlas',
    'frames',
  ];
  static const List<String> _portraitFields = <String>[
    'id',
    'atlas',
    'frame',
  ];

  /// Decodes [source] into a validated [CharacterAnimationManifest].
  CharacterAnimationManifest decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        '$jsonDocumentRoot: malformed JSON: ${error.message}',
        code: 'malformed_json',
      );
    }

    final root = readJsonObject(decoded, jsonDocumentRoot);
    rejectUnknownJsonFields(root, _rootFields, jsonDocumentRoot);
    requireJsonSchemaVersion(root, supported: supportedSchemaVersion);

    final id = readJsonString(root, 'id', jsonDocumentRoot);
    final requirements = _decodeRequirements(
      readJsonObjectField(root, 'requirements', jsonDocumentRoot),
    );
    final bodyAnimations = _decodeBodyAnimations(
      readJsonList(root, 'bodyAnimations', jsonDocumentRoot),
    );
    final reactions = _decodeReactions(
      readJsonList(root, 'reactions', jsonDocumentRoot),
    );
    final portraits = _decodePortraits(
      readJsonList(root, 'portraits', jsonDocumentRoot),
    );

    try {
      return CharacterAnimationManifest(
        id: id,
        requirements: requirements,
        bodyAnimations: bodyAnimations,
        reactions: reactions,
        portraits: portraits,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(_manifestPath(error), error);
    }
  }

  CharacterAnimationRequirements _decodeRequirements(Map<String, Object?> map) {
    const path = r'$.requirements';
    rejectUnknownJsonFields(map, _requirementsFields, path);

    final bodyRequirements = <BodyAnimationRequirement>[];
    final stateValues = readJsonList(map, 'bodyStates', path);
    for (var index = 0; index < stateValues.length; index++) {
      bodyRequirements.add(
        _decodeBodyStateRequirement(
          stateValues[index],
          '$path.bodyStates[$index]',
        ),
      );
    }

    try {
      return CharacterAnimationRequirements(
        bodyRequirements: bodyRequirements,
        reactions: _readStringList(map, 'reactions', path),
        portraits: _readStringList(map, 'portraits', path),
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(
        error.name == null ? path : '$path.${error.name}',
        error,
      );
    }
  }

  BodyAnimationRequirement _decodeBodyStateRequirement(
    Object? value,
    String path,
  ) {
    final map = readJsonObject(value, path);
    rejectUnknownJsonFields(map, _bodyStateRequirementFields, path);

    final stateText = readJsonString(map, 'state', path);
    final BodyAnimationState state;
    try {
      state = BodyAnimationState(stateText);
    } on ArgumentError catch (error) {
      throw invalidJsonValue('$path.state', error);
    }

    final facings = <CharacterFacing>[];
    if (map.containsKey('facings')) {
      final facingValues = readJsonList(map, 'facings', path);
      for (var index = 0; index < facingValues.length; index++) {
        final facingPath = '$path.facings[$index]';
        final facingValue = facingValues[index];
        if (facingValue is! String) {
          throw ContentFailure(
            '$facingPath: expected a string',
            code: 'invalid_type',
          );
        }
        try {
          facings.add(CharacterFacing(facingValue));
        } on ArgumentError catch (error) {
          throw invalidJsonValue(facingPath, error);
        }
      }
    }

    try {
      return BodyAnimationRequirement(state: state, facings: facings);
    } on ArgumentError catch (error) {
      throw invalidJsonValue('$path.facings', error);
    }
  }

  List<CharacterBodyAnimation> _decodeBodyAnimations(List<Object?> values) {
    const path = r'$.bodyAnimations';
    final animations = <CharacterBodyAnimation>[];
    for (var index = 0; index < values.length; index++) {
      animations.add(_decodeBodyAnimation(values[index], '$path[$index]'));
    }
    return animations;
  }

  CharacterBodyAnimation _decodeBodyAnimation(Object? value, String path) {
    final map = readJsonObject(value, path);
    rejectUnknownJsonFields(map, _bodyAnimationFields, path);

    final stateText = readJsonString(map, 'state', path);
    final BodyAnimationState state;
    try {
      state = BodyAnimationState(stateText);
    } on ArgumentError catch (error) {
      throw invalidJsonValue('$path.state', error);
    }

    final CharacterFacing? facing;
    if (map.containsKey('facing')) {
      final facingText = readJsonString(map, 'facing', path);
      try {
        facing = CharacterFacing(facingText);
      } on ArgumentError catch (error) {
        throw invalidJsonValue('$path.facing', error);
      }
    } else {
      facing = null;
    }

    try {
      return CharacterBodyAnimation(
        id: readJsonString(map, 'id', path),
        state: state,
        facing: facing,
        atlasPath: _readAtlasPath(map, path),
        frameKeys: _readStringList(map, 'frames', path),
        loop: readJsonBoolean(map, 'loop', path),
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(_animationPath(path, error), error);
    }
  }

  List<CharacterReaction> _decodeReactions(List<Object?> values) {
    const path = r'$.reactions';
    final reactions = <CharacterReaction>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _reactionFields, itemPath);
      try {
        reactions.add(
          CharacterReaction(
            id: readJsonString(map, 'id', itemPath),
            atlasPath: _readAtlasPath(map, itemPath),
            frameKeys: _readStringList(map, 'frames', itemPath),
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(_animationPath(itemPath, error), error);
      }
    }
    return reactions;
  }

  List<CharacterPortrait> _decodePortraits(List<Object?> values) {
    const path = r'$.portraits';
    final portraits = <CharacterPortrait>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _portraitFields, itemPath);
      try {
        portraits.add(
          CharacterPortrait(
            id: readJsonString(map, 'id', itemPath),
            atlasPath: _readAtlasPath(map, itemPath),
            frameKey: readJsonString(map, 'frame', itemPath),
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(_animationPath(itemPath, error), error);
      }
    }
    return portraits;
  }

  String _readAtlasPath(Map<String, Object?> map, String parentPath) {
    final path = jsonChildPath(parentPath, 'atlas');
    final value = readJsonString(map, 'atlas', parentPath);
    if (value.trim().isEmpty) {
      throw ContentFailure('$path: must not be blank', code: 'invalid_value');
    }
    if (value.startsWith('/') ||
        value.contains(r'\\') ||
        value.contains('\\') ||
        RegExp(r'(^|/)\\.\\.(/|$)').hasMatch(value)) {
      throw ContentFailure(
        '$path: must be a relative asset path using forward slashes',
        code: 'invalid_value',
      );
    }
    return value;
  }

  List<String> _readStringList(
    Map<String, Object?> map,
    String key,
    String parentPath,
  ) {
    final path = jsonChildPath(parentPath, key);
    final values = readJsonList(map, key, parentPath);
    final result = <String>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final value = values[index];
      if (value is! String) {
        throw ContentFailure(
          '$itemPath: expected a string',
          code: 'invalid_type',
        );
      }
      result.add(value);
    }
    return result;
  }

  String _animationPath(String path, ArgumentError error) =>
      switch (error.name) {
        'id' => '$path.id',
        'atlasPath' => '$path.atlas',
        'frameKeys' => '$path.frames',
        'frameKey' => '$path.frame',
        _ => path,
      };

  String _manifestPath(ArgumentError error) => switch (error.name) {
    'id' => r'$.id',
    'requirements' => r'$.requirements',
    'bodyAnimations' => r'$.bodyAnimations',
    'reactions' => r'$.reactions',
    'portraits' => r'$.portraits',
    _ => jsonDocumentRoot,
  };
}
