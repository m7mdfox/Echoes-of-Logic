/// Progress of a single quest.
///
/// Pure Dart: the save layer stores [name] as a string, so renaming a value is a
/// persisted-format change.
enum QuestStatus { notStarted, active, completed }
