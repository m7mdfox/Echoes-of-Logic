import 'world_definition.dart';

/// Loads authored [WorldDefinition]s by region identity.
///
/// The contract lives in the domain layer so callers depend on an abstraction,
/// not on assets, JSON or the file system. Implementations translate missing or
/// malformed content into a typed `ContentFailure`. Loading by [regionId] is
/// what lets both a region transition and a `Continue` restore resolve the
/// region the player actually is in.
abstract interface class WorldDefinitionRepository {
  /// Returns the definition for [regionId], or throws a `ContentFailure` when
  /// the region is unknown or its content is missing or invalid.
  Future<WorldDefinition> loadWorldDefinition(String regionId);
}
