/// LOGIC: TurnClock
/// Formats the 72-hour turn window and detects expired turns.
/// Used by match cards, the turn header and the unit tests.
library;

/// Pure helpers around the 72-hour server deadline.
class TurnClock {
  const TurnClock._();

  /// The server window: exactly 72 hours per turn.
  static const Duration turnWindow = Duration(hours: 72);

  /// Deadline for a turn that started at the given moment.
  static DateTime deadlineFrom(DateTime startedAt) => startedAt.add(turnWindow);

  /// Time left before the deadline (never negative).
  static Duration remaining(DateTime? deadline, {DateTime? now}) {
    // 1. A missing deadline means the clock has not started yet.
    if (deadline == null) {
      return Duration.zero;
    }

    // 2. Compare against now and clamp at zero so labels never say -3h.
    final DateTime clock = now ?? DateTime.now();
    final Duration left = deadline.difference(clock);
    return left.isNegative ? Duration.zero : left;
  }

  /// True when the deadline has already passed.
  static bool isExpired(DateTime? deadline, {DateTime? now}) {
    if (deadline == null) {
      return false;
    }
    final DateTime clock = now ?? DateTime.now();
    return clock.isAfter(deadline);
  }

  /// Compact label such as 2d 5h left, 5h 30m left or 45m left.
  static String formatRemaining(DateTime? deadline, {DateTime? now}) {
    // 1. No deadline means the match has not started its turn clock.
    if (deadline == null) {
      return '-';
    }

    // 2. Expired clocks are reported in one short word.
    if (isExpired(deadline, now: now)) {
      return 'Expired';
    }

    // 3. Otherwise show days, hours or minutes depending on the remainder.
    final Duration left = remaining(deadline, now: now);
    final int days = left.inDays;
    final int hours = left.inHours % 24;
    final int minutes = left.inMinutes % 60;

    if (days > 0) {
      return '${days}d ${hours}h left';
    }
    if (hours > 0) {
      return '${hours}h ${minutes}m left';
    }
    if (minutes > 0) {
      return '${minutes}m left';
    }
    return 'under a minute left';
  }

  /// Full deadline label such as Due 12 Mar 2026, 09:00.
  static String formatDeadline(DateTime? deadline) {
    if (deadline == null) {
      return 'No deadline yet';
    }
    final DateTime local = deadline.toLocal();
    return 'Due ${_twoDigits(local.day)} ${_monthName(local.month)} '
        '${local.year}, ${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
  }

  /// Pads a number to two digits.
  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  /// Three-letter month name without pulling in the intl package.
  static String _monthName(int month) {
    const List<String> names = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (month < 1 || month > 12) {
      return '???';
    }
    return names[month - 1];
  }
}
