import 'dart:async';

import 'character_animation_resources.dart';
import 'character_animation_resources_loader.dart';

/// Decodes each character's art once and reuses it for the app's lifetime.
///
/// The protagonist's atlases used to be decoded twice per session - once for
/// the overworld engine and once for each battle - and the battle only started
/// that work after the background and box sequences had finished. This cache
/// removes the repeat: the first [preload] or [load] decodes, every later call
/// (including later battles) returns immediately.
///
/// Ownership: the cache owns the decoded images and releases them in [dispose].
/// Callers receive a borrowed view, so disposing it at the end of a battle
/// never frees images the overworld is still drawing.
final class CharacterAnimationResourcesCache {
  CharacterAnimationResourcesCache({
    required CharacterAnimationResourcesLoader loader,
  }) : _loader = loader;

  final CharacterAnimationResourcesLoader _loader;

  /// One completed or in-flight decode per character id, completing with the
  /// owning instance rather than a borrowed view.
  final Map<String, Future<CharacterAnimationResources>> _entries =
      <String, Future<CharacterAnimationResources>>{};

  /// The owning instance per character, behind every borrowed view handed out.
  final Map<String, CharacterAnimationResources> _owned =
      <String, CharacterAnimationResources>{};

  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// Returns a borrowed view of [characterId]'s art, decoding it on first use.
  ///
  /// Concurrent and later calls share the same decode. A failed decode is
  /// evicted so a later attempt can retry instead of caching the failure.
  Future<CharacterAnimationResources> load(String characterId) {
    if (_disposed) {
      return Future<CharacterAnimationResources>.error(
        StateError('CharacterAnimationResourcesCache has been disposed.'),
      );
    }
    final existing = _entries[characterId];
    if (existing != null) {
      // Every caller gets its own view: disposing one must never invalidate
      // the resources another owner still holds.
      return existing.then((owned) => owned.borrow());
    }

    final completer = Completer<CharacterAnimationResources>();
    _entries[characterId] = completer.future;
    _loader
        .loadCharacter(characterId)
        .then<void>(
          (resources) {
            if (_disposed) {
              resources.dispose();
              if (!completer.isCompleted) {
                completer.completeError(
                  StateError(
                    'CharacterAnimationResourcesCache was disposed '
                    'while "$characterId" was loading.',
                  ),
                );
              }
              return;
            }
            _owned[characterId] = resources;
            if (!completer.isCompleted) {
              completer.complete(resources);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            _entries.remove(characterId);
            if (!completer.isCompleted) {
              completer.completeError(error, stackTrace);
            }
          },
        );
    return completer.future.then((owned) => owned.borrow());
  }

  /// Returns [characterId]'s art if it is already decoded, without waiting.
  ///
  /// Lets a screen that is about to appear draw the sprite on its very first
  /// frame when the character was preloaded, instead of waiting a frame for the
  /// future to resume.
  CharacterAnimationResources? peek(String characterId) {
    if (_disposed) {
      return null;
    }
    return _owned[characterId]?.borrow();
  }

  /// Starts decoding [characterId] without waiting for it.
  ///
  /// Failures are swallowed here on purpose: a preload must never surface an
  /// error to a screen that has not asked to display the art yet. A consumer
  /// that later calls [load] still gets the original failure.
  void preload(String characterId) {
    load(characterId).then<void>((_) {}, onError: (Object _) {});
  }

  /// Releases every image this cache owns. Idempotent.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final resources in _owned.values) {
      resources.dispose();
    }
    _owned.clear();
    _entries.clear();
  }
}
