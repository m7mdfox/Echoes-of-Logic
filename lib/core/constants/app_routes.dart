/// Central route paths and names.
///
/// Screens and callers use these constants instead of string literals so that
/// renames are caught by the analyzer.
abstract final class AppRoutes {
  static const String home = '/';
  static const String homeName = 'home';

  static const String openingCutscene = '/opening-cutscene';
  static const String openingCutsceneName = 'opening-cutscene';

  static const String game = '/game';
  static const String gameName = 'game';

  static const String battle = '/battle';
  static const String battleName = 'battle';

  static const String online = '/online';
  static const String onlineName = 'online';
}
