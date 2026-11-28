/// PAGE: PresetsPage
/// Formation library: browse the three starters, then save, edit or delete the
/// player own `saved_formations` rows.
/// Used by HomePage through the Edit Presets icon.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/logic/formation_draft.dart';
import '../../core/logic/formation_validator.dart';
import '../../core/models/app_exception.dart';
import '../../core/models/formation_validation_result.dart';
import '../../core/models/saved_formation.dart';
import '../../core/models/starter_formation.dart';
import '../../core/services/preset_service.dart';
import '../organisms/formation_editor.dart';
import '../templates/editor_template.dart';

/// Owns the draft, the saved preset list and the save / delete requests.
class PresetsPage extends StatefulWidget {
  /// Creates the library page; both dependencies are optional test seams.
  const PresetsPage({super.key, this.presetService, this.initialPresets});

  /// Key for the delete-my-preset button in the pinned bar.
  static const Key deleteKey = Key('presets-delete');

  /// Service seam so the page can be pumped without Supabase.
  final PresetService? presetService;

  /// Presets already loaded by the caller, mainly for the widget tests.
  final List<SavedFormation>? initialPresets;

  @override
  State<PresetsPage> createState() => _PresetsPageState();
}

/// Holds the draft, the cached presets and the editing target.
class _PresetsPageState extends State<PresetsPage> {
  final FormationDraft _draft = FormationDraft();
  List<SavedFormation> _presets = <SavedFormation>[];
  SavedFormation? _loadedPreset;
  PresetService? _createdService;
  bool _isBusy = false;

  /// Preset service handle, created only when a request actually runs.
  PresetService get _service =>
      widget.presetService ?? (_createdService ??= PresetService());

  @override
  void initState() {
    super.initState();
    // 1. A caller-supplied list skips the first network read.
    final List<SavedFormation>? injected = widget.initialPresets;
    if (injected != null) {
      _presets = List<SavedFormation>.of(injected);
      return;
    }
    unawaited(_loadPresets());
  }

  @override
  Widget build(BuildContext context) {
    // 1. The editor is the flexible slot; the template pins the action bar.
    // 2. A scroll view keeps the tall board and tray reachable on a phone.
    return EditorTemplate(
      appBar: AppBar(title: const Text('Formation presets')),
      boardSlot: const SizedBox.shrink(),
      traySlot: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: FormationEditor(
          draft: _draft,
          savedFormations: _presets,
          onDraftChanged: () => setState(() {}),
          onLoadStarter: _loadStarter,
          onLoadSaved: _loadSaved,
          onSave: _save,
        ),
      ),
      actionBar: _buildActionBar(context),
    );
  }

  /// The editing summary plus the delete action.
  Widget _buildActionBar(BuildContext context) {
    final SavedFormation? loaded = _loadedPreset;
    final bool canDelete = loaded != null && !_isBusy;

    // 1. The status line says which preset Save will write to.
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            _statusLabel(),
            softWrap: true,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          key: PresetsPage.deleteKey,
          onPressed: canDelete ? _confirmDelete : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Delete'),
        ),
      ],
    );
  }

  /// `New preset · 3/21 pieces` or `Editing "X" · 21/21 pieces`.
  String _statusLabel() {
    final SavedFormation? loaded = _loadedPreset;
    final String count = '${_draft.placedCount} / ${FormationDraft.pieceCount}';
    if (loaded == null) {
      return 'New preset · $count pieces';
    }
    return 'Editing "${loaded.name}" · $count pieces';
  }

  /// Loads every saved preset owned by the signed-in player.
  Future<void> _loadPresets() async {
    try {
      final List<SavedFormation> presets = await _service.fetchPresets();
      if (!mounted) {
        return;
      }
      setState(() => _presets = presets);
    } catch (error) {
      _showMessage(_messageFor(error));
    }
  }

  /// Loads one of the three read-only starter formations.
  void _loadStarter(StarterFormation preset) {
    // 1. Built-in presets cannot be edited, so the target is cleared.
    setState(() {
      _draft.loadPlacements(preset.placements);
      _loadedPreset = null;
    });
  }

  /// Loads a saved preset and remembers it as the editing target.
  void _loadSaved(SavedFormation preset) {
    // 1. Remembering the row makes Save update it instead of duplicating it.
    setState(() {
      _draft.loadPlacements(preset.placements);
      _loadedPreset = preset;
    });
  }

  /// Validates the draft, asks for a name, then creates or updates the row.
  Future<void> _save() async {
    // 1. Never send a draft the arbiter would reject.
    final FormationValidationResult validation = FormationValidator.validate(
      _draft,
    );
    if (!validation.isValid) {
      _showMessage(validation.firstIssue ?? 'Finish the formation first.');
      return;
    }

    // 2. The dialog defaults to the name of the preset being edited.
    final String? name = await _askForName();
    if (name == null) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      final SavedFormation saved;
      final SavedFormation? loaded = _loadedPreset;
      if (loaded == null) {
        saved = await _service.createPreset(
          name: name,
          placements: _draft.toPlacements(),
        );
      } else {
        saved = await _service.updatePreset(
          presetId: loaded.id,
          name: name,
          placements: _draft.toPlacements(),
        );
      }

      if (!mounted) {
        return;
      }

      // 3. The saved row becomes the editing target and the newest entry.
      setState(() {
        _loadedPreset = saved;
        _presets = <SavedFormation>[
          saved,
          ..._presets.where((SavedFormation item) => item.id != saved.id),
        ];
      });
      _showMessage('Preset saved.');
    } on AppException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('We could not save the preset. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  /// Asks for a preset name, returning null when the player cancels.
  Future<String?> _askForName() async {
    String name = _loadedPreset?.name ?? '';

    // 1. A TextFormField owns its own controller, so nothing leaks here.
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Preset name'),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          maxLength: SavedFormation.maxNameLength,
          decoration: const InputDecoration(labelText: 'Name', counterText: ''),
          onChanged: (String value) => name = value.trim(),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(name),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Save'),
          ),
        ],
      ),
    ).then((String? value) => value == null || value.isEmpty ? null : value);
  }

  /// Confirms, then deletes the preset that is currently being edited.
  Future<void> _confirmDelete() async {
    final SavedFormation? preset = _loadedPreset;
    if (preset == null) {
      return;
    }

    // 1. Deleting asks first because a preset is hand made.
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('Delete "${preset.name}"?'),
        content: const Text(
          'The saved formation is removed from your account.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      await _service.deletePreset(preset.id);
      if (!mounted) {
        return;
      }

      // 2. The row disappears from the list and the draft is cleared.
      setState(() {
        _presets = _presets
            .where((SavedFormation item) => item.id != preset.id)
            .toList();
        _loadedPreset = null;
        _draft.clear();
      });
      _showMessage('Preset deleted.');
    } on AppException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('We could not delete the preset. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  /// Shows one floating SnackBar on the page messenger.
  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message, softWrap: true)));
  }

  /// Turns any failure into a sentence safe to show.
  String _messageFor(Object error) {
    if (error is AppException) {
      return error.message;
    }
    return 'We could not load your presets. Please try again.';
  }
}
