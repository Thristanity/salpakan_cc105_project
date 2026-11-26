/// MODEL: PushEvent
/// A parsed FCM payload (`data.type`, `data.matchId`, title and body).
/// Used by PushService streams and the floating SnackBar in app.dart.
library;

import 'push_event_type.dart';

/// One push notification ready for the UI layer.
class PushEvent {
  const PushEvent({
    required this.type,
    required this.matchId,
    this.title = '',
    this.body = '',
  });

  /// Which of the five events this is.
  final PushEventType type;

  /// Match the notification refers to (empty when the payload is broken).
  final String matchId;

  /// Notification title from FCM.
  final String title;

  /// Notification body from FCM.
  final String body;

  /// Builds an event from raw FCM data, or returns null when unusable.
  static PushEvent? tryParse({
    required Map<String, dynamic> data,
    String? title,
    String? body,
  }) {
    // 1. `matchId` is mandatory: without it the push cannot be routed.
    final String matchId = data['matchId']?.toString() ?? '';
    if (matchId.isEmpty) {
      return null;
    }

    // 2. Keep the title and body so the SnackBar can mirror the system push.
    return PushEvent(
      type: PushEventType.fromWireValue(data['type']?.toString()),
      matchId: matchId,
      title: title ?? '',
      body: body ?? '',
    );
  }

  /// Text shown by the in-app floating SnackBar.
  String get snackBarMessage {
    if (body.isNotEmpty) {
      return body;
    }
    return title.isNotEmpty ? title : 'Salpakan! update';
  }
}
