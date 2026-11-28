/// TEST: PushEvent
/// Verifies the five FCM payload types, the unroutable payload guard and the
/// floating SnackBar text.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:salpakan_cc105_project/core/models/push_event.dart';
import 'package:salpakan_cc105_project/core/models/push_event_type.dart';

void main() {
  group('PushEvent.tryParse', () {
    test('parses the five types the Edge Functions emit', () {
      // 1. These wire values come straight from NOTIFICATION_TYPES.
      final Map<String, PushEventType> expected = <String, PushEventType>{
        'match_joined': PushEventType.matchJoined,
        'rps_ready': PushEventType.rpsReady,
        'your_turn': PushEventType.yourTurn,
        'draw_offered': PushEventType.drawOffered,
        'match_finished': PushEventType.matchFinished,
      };

      // 2. Every value maps to its enum and keeps the routing match id.
      for (final MapEntry<String, PushEventType> entry in expected.entries) {
        final PushEvent? event = PushEvent.tryParse(
          data: <String, dynamic>{'type': entry.key, 'matchId': 'm-1'},
        );
        expect(event, isNotNull, reason: entry.key);
        expect(event!.type, entry.value);
        expect(event.type.wireValue, entry.key);
        expect(event.matchId, 'm-1');
        expect(event.type.opensMatch, isTrue);
      }
    });

    test('keeps the system title and body for the SnackBar', () {
      // 1. The payload mirrors what Android printed in the status bar.
      final PushEvent? event = PushEvent.tryParse(
        data: <String, dynamic>{'type': 'your_turn', 'matchId': 'm-2'},
        title: 'Your turn',
        body: 'Kalaban made move 3. You have 72 hours to reply.',
      );

      expect(event, isNotNull);
      expect(event!.title, 'Your turn');
      expect(event.body, contains('move 3'));
      expect(event.snackBarMessage, contains('move 3'));
    });

    test('an unreadable type still routes to its match', () {
      // 1. A future server event must not crash an older build.
      final PushEvent? event = PushEvent.tryParse(
        data: <String, dynamic>{'type': 'friend_request', 'matchId': 'm-3'},
      );

      expect(event, isNotNull);
      expect(event!.type, PushEventType.unknown);
      expect(event.type.opensMatch, isFalse);
      expect(event.matchId, 'm-3');
    });

    test('a payload without a match id is dropped', () {
      // 1. Without a target the tap cannot be routed anywhere.
      expect(
        PushEvent.tryParse(
          data: <String, dynamic>{'type': 'your_turn'},
          title: 'Your turn',
        ),
        isNull,
      );
    });

    test('the SnackBar text falls back from body to title', () {
      // 1. No body, so the title is shown instead.
      const PushEvent titled = PushEvent(
        type: PushEventType.drawOffered,
        matchId: 'm-4',
        title: 'Draw offered',
      );
      expect(titled.snackBarMessage, 'Draw offered');

      // 2. Neither field is set, so the neutral line is used.
      const PushEvent empty = PushEvent(
        type: PushEventType.matchFinished,
        matchId: 'm-5',
      );
      expect(empty.snackBarMessage, 'Salpakan! update');
    });
  });
}
