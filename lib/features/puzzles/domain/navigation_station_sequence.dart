const navigationStationId = 'pathmere_navigation_station';

/// Circuit IDs in the order the player repairs the navigation station.
const navigationStationPuzzleIds = <String>[
  navigationStationId,
  'pathmere_navigation_relay_2',
  'pathmere_navigation_core_3',
];

bool isNavigationStationRepaired(Iterable<String> solvedPuzzleIds) =>
    navigationStationPuzzleIds.every(solvedPuzzleIds.contains);
