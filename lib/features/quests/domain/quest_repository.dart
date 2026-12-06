import 'quest_definition.dart';

/// Source of authored quest definitions.
///
/// Implementations live in `lib/data/repositories/`; application code depends
/// only on this contract, so quest content can move without touching features.
abstract interface class QuestRepository {
  Future<List<QuestDefinition>> loadQuests();
}
