/// MODEL: PushEventType
/// The five notification types emitted by the Edge Functions.
/// Used by PushService, the foreground SnackBar and the tap router.
library;

/// Kept in sync with `NOTIFICATION_TYPES` in `notifications.ts`.
enum PushEventType {
  matchJoined('match_joined'),
  rpsReady('rps_ready'),
  yourTurn('your_turn'),
  drawOffered('draw_offered'),
  matchFinished('match_finished'),
  unknown('unknown');

  const PushEventType(this.wireValue);

  /// Value stored in the FCM `data.type` field.
  final String wireValue;

  /// True when tapping this push should open the match screen.
  bool get opensMatch => this != unknown;

  /// Parses a `data.type` value, falling back to `unknown`.
  static PushEventType fromWireValue(String? value) {
    for (final PushEventType type in values) {
      if (type.wireValue == value) {
        return type;
      }
    }
    return unknown;
  }
}
