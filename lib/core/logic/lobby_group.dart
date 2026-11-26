/// LOGIC: LobbyGroup
/// The four sections of the Home match list, in display order.
/// Used by LobbyGrouping and the HomeTemplate section headers.
library;

/// Which Home section a match belongs to.
enum LobbyGroup {
  yourTurn('Your Turn'),
  actionNeeded('Action Needed'),
  waiting('Waiting'),
  history('History');

  const LobbyGroup(this.label);

  /// Section header text.
  final String label;

  /// Active sections in the order the Home list renders them.
  static const List<LobbyGroup> activeOrder = <LobbyGroup>[
    yourTurn,
    actionNeeded,
    waiting,
  ];

  /// True when matches in this section still use an open slot.
  bool get usesOpenSlot => this != history;
}
