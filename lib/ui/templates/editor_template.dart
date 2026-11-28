/// TEMPLATE: EditorTemplate
/// Scaffold shell for the formation editor with a pinned bottom action bar.
/// Used by PresetsPage and SetupPage (Milestone 5); it holds no draft logic.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Layout skeleton: app bar, optional status, board, tray and a pinned bar.
class EditorTemplate extends StatelessWidget {
  /// Creates the editor shell from its named slots.
  const EditorTemplate({
    super.key,
    required this.appBar,
    required this.boardSlot,
    required this.traySlot,
    required this.actionBar,
    this.statusSlot,
  });

  /// App bar slot with the preset name, save icon and help icon.
  final PreferredSizeWidget appBar;

  /// Optional status or header slot, normally the validation hint.
  final Widget? statusSlot;

  /// Board slot: the 8x9 grid with the three interactive home rows.
  final Widget boardSlot;

  /// Tray slot: the 15-rank / 21-piece picker list.
  final Widget traySlot;

  /// Pinned bottom bar slot, normally Load, Save and Lock in.
  final Widget actionBar;

  @override
  Widget build(BuildContext context) {
    final Widget? status = statusSlot;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Optional status line sits directly under the app bar.
    // 2. Board then tray fill the body; the tray is the flexible part.
    return Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (status != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: status,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: boardSlot,
            ),
            Expanded(child: traySlot),
          ],
        ),
      ),

      // 3. The action bar is pinned, so it never scrolls away from the thumb.
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(color: AppTheme.boardFrame.withValues(alpha: 0.2)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: actionBar,
          ),
        ),
      ),
    );
  }
}
