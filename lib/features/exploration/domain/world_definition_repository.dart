import 'world_definition.dart';

/// Loads the authored [WorldDefinition] a game session should use.
///
/// The contract lives in the domain layer so callers depend on an abstraction,
/// not on assets, JSON or the file system. Implementations translate missing or
/// malformed content into a typed `ContentFailure`.
abstract interface class WorldDefinitionRepository {
  /// Returns the world definition, or throws a `ContentFailure` when the
  /// content is missing or invalid.
  Future<WorldDefinition> loadWorldDefinition();
}
