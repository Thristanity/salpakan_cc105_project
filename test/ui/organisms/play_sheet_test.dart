/// TEST: PlaySheet organism
/// Verifies the Private/Public tabs, multiline titles and the five-slot cap.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/models/challenge_preview.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/organisms/play_sheet.dart';

/// A 61-character taunt that must wrap inside the three-line title field.
const String _taunt =
    'Friday night generals match with the squad, no mercy at all';

/// Hosts one play sheet at a tall phone size.
Widget _host({
  bool isAtCap = false,
  ValueChanged<String>? onJoinByCode,
  ValueChanged<String>? onCreateRoom,
  ValueChanged<String>? onPostChallenge,
  ValueChanged<String>? onJoinChallenge,
  ValueChanged<String>? onCancelChallenge,
  List<ChallengePreview> challenges = const <ChallengePreview>[],
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: PlaySheet(
        isAtCap: isAtCap,
        slotLabel: isAtCap ? 'Active Matches 5 / 5' : 'Active Matches 2 / 5',
        defaultRoomTitle: "Bantay's Room",
        defaultChallengeTitle: "Bantay's Challenge",
        publicChallenges: challenges,
        onJoinByCode: onJoinByCode ?? (String code) {},
        onCreateRoom: onCreateRoom ?? (String title) {},
        onPostChallenge: onPostChallenge ?? (String title) {},
        onJoinChallenge: onJoinChallenge ?? (String matchId) {},
        onCancelChallenge: onCancelChallenge ?? (String matchId) {},
      ),
    ),
  );
}

/// Uses a tall phone surface so both tabs scroll into view.
void _useTallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Scrolls a control into view, taps it and rebuilds one frame.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

/// Switches the sheet to the Public tab.
Future<void> _openPublicTab(WidgetTester tester) async {
  await tester.tap(find.byKey(PlaySheet.tabPublicKey));
  await tester.pumpAndSettle();
}

void main() {
  group('PlaySheet', () {
    testWidgets('private tab shows the code field and multiline titles', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      await tester.pumpWidget(_host());

      // 1. The Private tab is the default and owns both room controls.
      expect(find.text('Join room'), findsOneWidget);
      expect(find.text('Create room'), findsOneWidget);

      // 2. The code field is capped at six characters.
      final TextField codeField = tester.widget<TextField>(
        find.byKey(PlaySheet.roomCodeFieldKey),
      );
      expect(codeField.maxLength, 6);
      expect(codeField.controller!.text, isEmpty);

      // 3. The title field is an 80-character, three-line multiline field.
      final TextField titleField = tester.widget<TextField>(
        find.byKey(PlaySheet.roomTitleFieldKey),
      );
      expect(titleField.maxLines, 3);
      expect(titleField.maxLength, 80);
      expect(titleField.controller!.text, "Bantay's Room");
    });

    testWidgets('create room reports the typed taunt', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      String? created;
      await tester.pumpWidget(
        _host(onCreateRoom: (String title) => created = title),
      );

      await tester.enterText(find.byKey(PlaySheet.roomTitleFieldKey), _taunt);
      await tester.pump();
      await _tap(tester, find.byKey(PlaySheet.createRoomKey));

      // 1. The trimmed taunt reaches the page unchanged.
      expect(created, _taunt);
      expect(tester.takeException(), isNull);
    });

    testWidgets('join by code uppercases six characters only', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      String? joined;
      await tester.pumpWidget(
        _host(onJoinByCode: (String code) => joined = code),
      );

      // 1. A short code is rejected with an inline message.
      await tester.enterText(find.byKey(PlaySheet.roomCodeFieldKey), 'abc');
      await _tap(tester, find.byKey(PlaySheet.joinByCodeKey));
      expect(joined, isNull);
      expect(find.text('Enter the 6-character room code.'), findsOneWidget);

      // 2. A full code is uppercased before it is reported.
      await tester.enterText(find.byKey(PlaySheet.roomCodeFieldKey), 'ab12cd');
      await _tap(tester, find.byKey(PlaySheet.joinByCodeKey));
      expect(joined, 'AB12CD');
    });

    testWidgets('public tab posts a challenge and lists open ones', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      String? posted;
      String? joined;
      String? cancelled;
      await tester.pumpWidget(
        _host(
          onPostChallenge: (String title) => posted = title,
          onJoinChallenge: (String matchId) => joined = matchId,
          onCancelChallenge: (String matchId) => cancelled = matchId,
          challenges: const <ChallengePreview>[
            ChallengePreview(
              matchId: 'match-1',
              title: 'Friday night',
              creatorName: 'Bantay',
              isOwner: false,
              slotIndex: 0,
            ),
            ChallengePreview(
              matchId: 'match-2',
              title: 'My own room',
              creatorName: 'Bantay',
              isOwner: true,
              slotIndex: 1,
            ),
          ],
        ),
      );
      await _openPublicTab(tester);

      // 1. The public title field is multiline and 80 characters long.
      expect(find.text('Post challenge'), findsOneWidget);
      final TextField field = tester.widget<TextField>(
        find.byKey(PlaySheet.challengeTitleFieldKey),
      );
      expect(field.maxLines, 3);
      expect(field.maxLength, 80);

      // 2. Posting reports the typed taunt.
      await tester.enterText(
        find.byKey(PlaySheet.challengeTitleFieldKey),
        _taunt,
      );
      await _tap(tester, find.byKey(PlaySheet.postChallengeKey));
      expect(posted, _taunt);

      // 3. Visitors join, owners cancel.
      await _tap(tester, find.text('Join'));
      expect(joined, 'match-1');
      await _tap(tester, find.text('Cancel'));
      expect(cancelled, 'match-2');
    });

    testWidgets('the cap blocks create but never blocks cancel', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      bool created = false;
      bool cancelled = false;
      await tester.pumpWidget(
        _host(
          isAtCap: true,
          onCreateRoom: (String title) => created = true,
          onCancelChallenge: (String matchId) => cancelled = true,
          challenges: const <ChallengePreview>[
            ChallengePreview(
              matchId: 'match-2',
              title: 'My own room',
              creatorName: 'Bantay',
              isOwner: true,
              slotIndex: 1,
            ),
          ],
        ),
      );

      // 1. The banner and the 5 / 5 pill mark the cap.
      expect(find.byKey(PlaySheet.capBannerKey), findsOneWidget);
      expect(find.textContaining('5 / 5'), findsOneWidget);

      // 2. Create room is disabled, so the callback never fires.
      final FilledButton createButton = tester.widget<FilledButton>(
        find.byKey(PlaySheet.createRoomKey),
      );
      expect(createButton.onPressed, isNull);
      await tester.tap(find.byKey(PlaySheet.createRoomKey));
      await tester.pump();
      expect(created, isFalse);

      // 3. Cancel still works, because freeing a slot is always allowed.
      await _openPublicTab(tester);
      await _tap(tester, find.text('Cancel'));
      expect(cancelled, isTrue);
    });
  });
}
