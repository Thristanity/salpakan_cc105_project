/// TEMPLATE: HomeTemplate
/// Scaffold shell for the single-screen lobby: app bar, alert, stats, list, FAB.
/// Used by HomePage (Milestone 5); it never fetches or groups any match data.
library;

import 'package:material_ui/material_ui.dart';

/// Fixed layout skeleton built from five named widget slots.
class HomeTemplate extends StatelessWidget {
  /// Creates the lobby shell from its five slots.
  const HomeTemplate({
    super.key,
    required this.appBar,
    required this.statsSlot,
    required this.listSlot,
    this.alertSlot,
    this.floatingActionButton,
  });

  /// App bar slot with the avatar, username, presets, theme and account icons.
  final PreferredSizeWidget appBar;

  /// Optional pinned alert, such as a sign-out or offline warning.
  final Widget? alertSlot;

  /// Stats strip slot: wins, losses, draws, win rate and the Active/History
  /// segmented toggle.
  final Widget statsSlot;

  /// Scrollable main list slot; the page passes its own ListView.
  final Widget listSlot;

  /// Play Now button slot, already disabled by the page when the cap is full.
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    // 1. The optional alert hugs the app bar so it cannot be scrolled away.
    final Widget? alert = alertSlot;

    // 2. Stats stay pinned, the list slot owns its own scrolling.
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (alert != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: alert,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: statsSlot,
            ),

            // 3. Expanded makes the list fill the rest of the screen.
            Expanded(child: listSlot),
          ],
        ),
      ),
    );
  }
}
