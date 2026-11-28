/// ORGANISM: PlaySheet
/// Bottom-sheet content with the Private room tab and the Public challenge tab.
/// Used by HomePage (Milestone 5) through showModalBottomSheet.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/challenge_preview.dart';
import '../../core/theme/app_theme.dart';
import '../atoms/status_pill.dart';
import '../molecules/public_challenge_tile.dart';

/// Two-tab play sheet that only reports user intent to the page.
class PlaySheet extends StatefulWidget {
  /// Creates the sheet from plain lobby values and callbacks.
  const PlaySheet({
    super.key,
    required this.isAtCap,
    required this.slotLabel,
    required this.defaultRoomTitle,
    required this.defaultChallengeTitle,
    required this.publicChallenges,
    required this.onJoinByCode,
    required this.onCreateRoom,
    required this.onPostChallenge,
    required this.onJoinChallenge,
    required this.onCancelChallenge,
    this.isBusy = false,
  });

  /// Key for the Private tab button.
  static const Key tabPrivateKey = Key('play-tab-private');

  /// Key for the Public tab button.
  static const Key tabPublicKey = Key('play-tab-public');

  /// Key for the join-by-code field.
  static const Key roomCodeFieldKey = Key('play-room-code');

  /// Key for the Join room button.
  static const Key joinByCodeKey = Key('play-join-code');

  /// Key for the private room title field.
  static const Key roomTitleFieldKey = Key('play-room-title');

  /// Key for the Create room button.
  static const Key createRoomKey = Key('play-create-room');

  /// Key for the public challenge title field.
  static const Key challengeTitleFieldKey = Key('play-challenge-title');

  /// Key for the Post challenge button.
  static const Key postChallengeKey = Key('play-post-challenge');

  /// Key for the five-slot cap banner.
  static const Key capBannerKey = Key('play-cap-banner');

  /// True when all five open slots are used.
  final bool isAtCap;

  /// Header pill text such as `Active Matches 4 / 5`.
  final String slotLabel;

  /// `<username>'s Room`, used as the prefilled room title.
  final String defaultRoomTitle;

  /// `<username>'s Challenge`, used as the prefilled challenge title.
  final String defaultChallengeTitle;

  /// Open public challenges, already ordered by the page.
  final List<ChallengePreview> publicChallenges;

  /// Reports a six-character room code.
  final ValueChanged<String> onJoinByCode;

  /// Reports the optional room title; empty means "use the default".
  final ValueChanged<String> onCreateRoom;

  /// Reports the optional challenge title; empty means "use the default".
  final ValueChanged<String> onPostChallenge;

  /// Reports the match id of a challenge to join.
  final ValueChanged<String> onJoinChallenge;

  /// Reports the match id of an own challenge to cancel.
  final ValueChanged<String> onCancelChallenge;

  /// True while a create, join or cancel request is in flight.
  final bool isBusy;

  @override
  State<PlaySheet> createState() => _PlaySheetState();
}

/// Owns the three text fields so the sheet keeps its text between rebuilds.
class _PlaySheetState extends State<PlaySheet> {
  /// Six-character code typed by the player.
  late final TextEditingController _roomCodeController;

  /// Optional room title, prefilled with the page default.
  late final TextEditingController _roomTitleController;

  /// Optional challenge title, prefilled with the page default.
  late final TextEditingController _challengeTitleController;

  /// Inline validation message for the room code.
  String? _codeError;

  /// True while create, join and post must stay disabled.
  bool get _isBlocked => widget.isAtCap || widget.isBusy;

  @override
  void initState() {
    super.initState();

    // 1. The title fields start on the defaults the page computed.
    _roomCodeController = TextEditingController();
    _roomTitleController = TextEditingController(text: widget.defaultRoomTitle);
    _challengeTitleController = TextEditingController(
      text: widget.defaultChallengeTitle,
    );
  }

  @override
  void dispose() {
    // 1. Every controller must be released with the sheet.
    _roomCodeController.dispose();
    _roomTitleController.dispose();
    _challengeTitleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. The sheet rises with the keyboard instead of covering the fields.
    // 2. One header and one tab bar, then a fixed-height tab view.
    return DefaultTabController(
      length: 2,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _buildHeader(context),
            const TabBar(
              tabs: <Widget>[
                Tab(key: PlaySheet.tabPrivateKey, text: 'Private'),
                Tab(key: PlaySheet.tabPublicKey, text: 'Public'),
              ],
            ),
            SizedBox(
              height: 360,
              child: TabBarView(
                children: <Widget>[
                  _buildPrivateTab(context),
                  _buildPublicTab(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Drag handle, title row, slot counter and the cap warning.
  Widget _buildHeader(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. A small grab handle shows the sheet can be dragged down.
    // 2. The slot pill turns into a warning banner when all five are used.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Wrap instead of Row: a long slot label moves to its own line.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              Text(
                'Play now',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              StatusPill(
                label: widget.slotLabel,
                icon: Icons.grid_view,
                isMuted: !widget.isAtCap,
              ),
            ],
          ),
          if (widget.isAtCap) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: PlaySheet.capBannerKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.lastMoveHighlight.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.lastMoveHighlight.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'All five slots are full. Finish or cancel a match to start '
                'another.',
                softWrap: true,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Private tab: join by code, or create a room with an optional taunt.
  Widget _buildPrivateTab(BuildContext context) {
    // 1. Join block first, because most players arrive with a code.
    // 2. Create block second, with the 80-character multiline title.
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      children: <Widget>[
        TextField(
          key: PlaySheet.roomCodeFieldKey,
          controller: _roomCodeController,
          enabled: !widget.isBusy,
          maxLength: 6,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Room code',
            hintText: 'ABC123',
            counterText: '',
            errorText: _codeError,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: PlaySheet.joinByCodeKey,
          onPressed: _isBlocked ? null : _joinByCode,
          child: const Text('Join room'),
        ),
        const SizedBox(height: 18),
        const Divider(),
        const SizedBox(height: 18),
        _buildTitleField(
          fieldKey: PlaySheet.roomTitleFieldKey,
          controller: _roomTitleController,
          label: 'Room title (optional)',
          hint: widget.defaultRoomTitle,
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: PlaySheet.createRoomKey,
          onPressed: _isBlocked
              ? null
              : () => widget.onCreateRoom(_roomTitleController.text.trim()),
          child: const Text('Create room'),
        ),
      ],
    );
  }

  /// Public tab: post a challenge, then browse and join open ones.
  Widget _buildPublicTab(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Post block first, then the open challenge list.
    // 2. Owners see Cancel, visitors see Join, both driven by isOwner.
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      children: <Widget>[
        _buildTitleField(
          fieldKey: PlaySheet.challengeTitleFieldKey,
          controller: _challengeTitleController,
          label: 'Challenge title (optional)',
          hint: widget.defaultChallengeTitle,
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: PlaySheet.postChallengeKey,
          onPressed: _isBlocked
              ? null
              : () => widget.onPostChallenge(
                  _challengeTitleController.text.trim(),
                ),
          child: const Text('Post challenge'),
        ),
        const SizedBox(height: 18),
        Text(
          'Open challenges',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        if (widget.publicChallenges.isEmpty)
          Text(
            'No open challenges right now. Post the first one!',
            softWrap: true,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
        for (final ChallengePreview challenge in widget.publicChallenges)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PublicChallengeTile(
              title: challenge.title,
              creatorName: challenge.creatorName,
              slotIndex: challenge.slotIndex,
              isOwner: challenge.isOwner,
              isBusy: widget.isBusy,
              onJoin: _isBlocked
                  ? _ignore
                  : () => widget.onJoinChallenge(challenge.matchId),
              onCancel: widget.isBusy
                  ? _ignore
                  : () => widget.onCancelChallenge(challenge.matchId),
            ),
          ),
        if (widget.isAtCap)
          Text(
            'Free a slot before joining a new challenge.',
            softWrap: true,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.lastMoveHighlight,
            ),
          ),
      ],
    );
  }

  /// Shared 80-character multiline field for both titles and taunts.
  Widget _buildTitleField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    // 1. Up to three wrapped lines, never a single clipped line.
    return TextField(
      key: fieldKey,
      controller: controller,
      enabled: !widget.isBusy,
      minLines: 1,
      maxLines: 3,
      maxLength: 80,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }

  /// Validates the six characters before reporting the code to the page.
  void _joinByCode() {
    final String code = _roomCodeController.text.trim().toUpperCase();

    // 1. The server accepts exactly six characters, so reject anything else.
    if (code.length != 6) {
      setState(() => _codeError = 'Enter the 6-character room code.');
      return;
    }

    // 2. A valid code clears the hint and goes straight to the page.
    setState(() => _codeError = null);
    widget.onJoinByCode(code);
  }

  /// No-op used while join and cancel are blocked by the cap or a request.
  void _ignore() {}
}
