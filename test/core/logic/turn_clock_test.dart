/// TEST: TurnClock
/// Verifies the 72-hour window, expiry checks and the countdown labels.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/turn_clock.dart';

void main() {
  group('TurnClock', () {
    final DateTime now = DateTime.utc(2026, 3, 2, 12);

    test('adds 72 hours to the turn start', () {
      final DateTime deadline = TurnClock.deadlineFrom(now);
      expect(deadline.difference(now), const Duration(hours: 72));
      expect(TurnClock.turnWindow, const Duration(hours: 72));
    });

    test('clamps the remaining time at zero', () {
      expect(
        TurnClock.remaining(now.subtract(const Duration(hours: 1)), now: now),
        Duration.zero,
      );
      expect(
        TurnClock.remaining(now.add(const Duration(hours: 5)), now: now),
        const Duration(hours: 5),
      );
      expect(TurnClock.remaining(null, now: now), Duration.zero);
    });

    test('detects expiry', () {
      expect(TurnClock.isExpired(null, now: now), isFalse);
      expect(
        TurnClock.isExpired(now.add(const Duration(minutes: 1)), now: now),
        isFalse,
      );
      expect(
        TurnClock.isExpired(now.subtract(const Duration(minutes: 1)), now: now),
        isTrue,
      );
    });

    test('formats days, hours and minutes', () {
      expect(TurnClock.formatRemaining(null, now: now), '-');
      expect(
        TurnClock.formatRemaining(now.subtract(const Duration(hours: 1)), now: now),
        'Expired',
      );
      expect(
        TurnClock.formatRemaining(now.add(const Duration(days: 2, hours: 5)), now: now),
        '2d 5h left',
      );
      expect(
        TurnClock.formatRemaining(now.add(const Duration(hours: 5, minutes: 30)), now: now),
        '5h 30m left',
      );
      expect(
        TurnClock.formatRemaining(now.add(const Duration(minutes: 45)), now: now),
        '45m left',
      );
      expect(
        TurnClock.formatRemaining(now.add(const Duration(seconds: 20)), now: now),
        'under a minute left',
      );
    });

    test('describes a missing deadline', () {
      expect(TurnClock.formatDeadline(null), 'No deadline yet');
    });
  });
}
