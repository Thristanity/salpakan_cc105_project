/// SERVICE: PresetService
/// Owner-scoped CRUD for `saved_formations`.
/// Used by PresetsPage and the in-match FormationEditor (Milestones 4-5).
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/error_mapper.dart';
import '../models/app_exception.dart';
import '../models/formation_placement.dart';
import '../models/saved_formation.dart';

/// Reads and writes the signed-in player formation presets.
class PresetService {
  PresetService({SupabaseClient? client, String? signedInUserId})
      : _client = client ?? Supabase.instance.client,
        _userId = signedInUserId;

  /// Explicit column list for `saved_formations`.
  static const String presetColumns =
      'id, user_id, name, placements, created_at';

  final SupabaseClient _client;
  final String? _userId;

  /// Signed-in user id, resolved lazily when it was not injected.
  String get userId => _userId ?? _client.auth.currentUser?.id ?? '';

  /// Loads every preset owned by the player, newest first.
  Future<List<SavedFormation>> fetchPresets() async {
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('saved_formations')
          .select(presetColumns)
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      // 1. Convert each row into the immutable preset model.
      final List<SavedFormation> presets = <SavedFormation>[];
      for (final Map<String, dynamic> row in rows) {
        presets.add(SavedFormation.fromJson(row));
      }
      return presets;
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PRESETS_FAILED');
    }
  }

  /// Creates one preset and returns the stored row.
  Future<SavedFormation> createPreset({
    required String name,
    required List<FormationPlacement> placements,
  }) async {
    // 1. Validate the name before touching the database.
    final String? problem = SavedFormation.validateName(name);
    if (problem != null) {
      throw AppException(code: 'INVALID_PRESET_NAME', message: problem);
    }

    // 2. Insert with an explicit select so the row comes back typed.
    try {
      final Map<String, dynamic> row = await _client
          .from('saved_formations')
          .insert(<String, dynamic>{
            'user_id': userId,
            'name': name.trim(),
            'placements': _placementsJson(placements),
          })
          .select(presetColumns)
          .single();
      return SavedFormation.fromJson(row);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PRESET_CREATE_FAILED');
    }
  }

  /// Renames and/or replaces the placements of one owned preset.
  Future<SavedFormation> updatePreset({
    required String presetId,
    String? name,
    List<FormationPlacement>? placements,
  }) async {
    // 1. Build only the columns the caller wants to change.
    final Map<String, dynamic> patch = <String, dynamic>{};
    if (name != null) {
      final String? problem = SavedFormation.validateName(name);
      if (problem != null) {
        throw AppException(code: 'INVALID_PRESET_NAME', message: problem);
      }
      patch['name'] = name.trim();
    }
    if (placements != null) {
      patch['placements'] = _placementsJson(placements);
    }

    // 2. An empty patch means there is nothing to save.
    if (patch.isEmpty) {
      throw const AppException(
        code: 'NOTHING_TO_UPDATE',
        message: 'Change the name or the formation before saving.',
      );
    }

    // 3. RLS already limits this update to the owner row.
    try {
      final Map<String, dynamic> row = await _client
          .from('saved_formations')
          .update(patch)
          .eq('id', presetId)
          .eq('user_id', userId)
          .select(presetColumns)
          .single();
      return SavedFormation.fromJson(row);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PRESET_UPDATE_FAILED');
    }
  }

  /// Deletes one owned preset.
  Future<void> deletePreset(String presetId) async {
    try {
      await _client
          .from('saved_formations')
          .delete()
          .eq('id', presetId)
          .eq('user_id', userId);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PRESET_DELETE_FAILED');
    }
  }

  /// Converts placements to the jsonb array shape.
  List<Map<String, dynamic>> _placementsJson(
    List<FormationPlacement> placements,
  ) {
    final List<Map<String, dynamic>> payload = <Map<String, dynamic>>[];
    for (final FormationPlacement placement in placements) {
      payload.add(placement.toJson());
    }
    return payload;
  }

  /// Converts a Postgrest failure into a generic, user-safe AppException.
  AppException _fromPostgrest(PostgrestException error, String fallbackCode) =>
      ErrorMapper.toAppException(
        error,
        scope: 'preset-service',
        fallbackCode: fallbackCode,
      );
}
