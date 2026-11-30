import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../constants/puzzle_patterns.dart';
import '../models/game_settings.dart';
import '../models/puzzle_record.dart';

/// パズルゲームのベスト記録を管理するサービス。
///
/// Number / Picture の記録を端末内に保存し、
/// ゲーム設定ごとに取得・更新・削除できる。
class RecordService {
  /// 記録データの保存キーに付ける接頭辞。
  static const String _recordPrefix = 'puzzle_record_';

  /// PuzzleRecordからSharedPreferences用のキーを生成する。
  String _getRecordKey(PuzzleRecord record) {
    return '$_recordPrefix${record.recordKey}';
  }

  /// ゲーム設定からSharedPreferences用のキーを生成する。
  String _createRecordKey({
    required GameType gameType,
    required int boardSize,
    required PuzzlePattern pattern,
    String? imageId,
  }) {
    final record = PuzzleRecord(
      gameType: gameType,
      boardSize: boardSize,
      pattern: pattern,
      imageId: imageId,
      bestTimeSeconds: 0,
      bestMoveCount: 0,
      achievedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );

    return _getRecordKey(record);
  }

  /// ベスト記録を保存・更新する。
  ///
  /// タイムと手数は、それぞれ独立して最良の値を保持する。
  /// 更新に成功した場合は true を返す。
  Future<bool> saveRecord(PuzzleRecord newRecord) async {
    final prefs = await SharedPreferences.getInstance();

    final key = _getRecordKey(newRecord);

    final existingJson = prefs.getString(key);

    PuzzleRecord recordToSave = newRecord;

    if (existingJson != null && existingJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(existingJson);

        if (decoded is Map<String, dynamic>) {
          final existingRecord = PuzzleRecord.fromJson(decoded);

          final improvedTime =
              newRecord.bestTimeSeconds <
              existingRecord.bestTimeSeconds;

          final improvedMoves =
              newRecord.bestMoveCount <
              existingRecord.bestMoveCount;

          recordToSave = PuzzleRecord(
            gameType: newRecord.gameType,
            boardSize: newRecord.boardSize,
            pattern: newRecord.pattern,
            imageId: newRecord.imageId,
            bestTimeSeconds: improvedTime
                ? newRecord.bestTimeSeconds
                : existingRecord.bestTimeSeconds,
            bestMoveCount: improvedMoves
                ? newRecord.bestMoveCount
                : existingRecord.bestMoveCount,
            achievedAt: improvedTime || improvedMoves
                ? newRecord.achievedAt
                : existingRecord.achievedAt,
          );
        }
      } on FormatException {
        // 保存データが不正な場合は新しい記録で上書きする。
      } on TypeError {
        // 保存データの型が不正な場合は新しい記録で上書きする。
      } on ArgumentError {
        // 保存データの内容が不正な場合は新しい記録で上書きする。
      }
    }

    final jsonString = jsonEncode(recordToSave.toJson());

    return await prefs.setString(key, jsonString);
  }

  /// 指定したゲーム設定のベスト記録を取得する。
  ///
  /// 記録が存在しない場合は null を返す。
  Future<PuzzleRecord?> getRecord({
    required GameType gameType,
    required int boardSize,
    required PuzzlePattern pattern,
    String? imageId,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    final key = _createRecordKey(
      gameType: gameType,
      boardSize: boardSize,
      pattern: pattern,
      imageId: imageId,
    );

    final jsonString = prefs.getString(key);

    if (jsonString == null || jsonString.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(jsonString);

      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return PuzzleRecord.fromJson(decoded);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  /// 保存されているすべてのベスト記録を取得する。
  Future<List<PuzzleRecord>> getAllRecords() async {
    final prefs = await SharedPreferences.getInstance();

    final records = <PuzzleRecord>[];

    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_recordPrefix)) {
        continue;
      }

      final jsonString = prefs.getString(key);

      if (jsonString == null || jsonString.isEmpty) {
        continue;
      }

      try {
        final decoded = jsonDecode(jsonString);

        if (decoded is Map<String, dynamic>) {
          records.add(PuzzleRecord.fromJson(decoded));
        }
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      } on ArgumentError {
        continue;
      }
    }

    return records;
  }

  /// 指定したゲーム設定の記録が存在するか確認する。
  Future<bool> hasRecord({
    required GameType gameType,
    required int boardSize,
    required PuzzlePattern pattern,
    String? imageId,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    final key = _createRecordKey(
      gameType: gameType,
      boardSize: boardSize,
      pattern: pattern,
      imageId: imageId,
    );

    return prefs.containsKey(key);
  }

  /// 指定したゲーム設定の記録を削除する。
  ///
  /// 削除に成功した場合は true を返す。
  Future<bool> deleteRecord({
    required GameType gameType,
    required int boardSize,
    required PuzzlePattern pattern,
    String? imageId,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    final key = _createRecordKey(
      gameType: gameType,
      boardSize: boardSize,
      pattern: pattern,
      imageId: imageId,
    );

    return await prefs.remove(key);
  }

  /// Number / Picture のすべてのベスト記録を削除する。
  Future<void> deleteAllRecords() async {
    final prefs = await SharedPreferences.getInstance();

    final keys = prefs.getKeys();

    for (final key in keys) {
      if (key.startsWith(_recordPrefix)) {
        await prefs.remove(key);
      }
    }
  }

  /// すべてのRecordsを一括置き換えする。
  ///
  /// ・既存のRecordsをすべて置き換える。
  /// ・Sound EffectsやVibrationなどの設定データには触れない。
  /// ・重複した記録がある場合は置き換えを行わない。
  /// ・保存途中で失敗した場合は、変更前のRecordsへの復元を試みる。
  ///
  /// 成功した場合は true、保存に失敗した場合は false を返す。
  Future<bool> replaceAllRecords(
    List<PuzzleRecord> records,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    // 置き換え前に、受け取ったRecordsの重複を確認する。
    final recordKeys = <String>{};

    for (final record in records) {
      final key = _getRecordKey(record);

      if (!recordKeys.add(key)) {
        return false;
      }
    }

    // 書き込み用JSONを先に作成する。
    // この段階では既存データを変更しない。
    final newRecordData = <String, String>{};

    for (final record in records) {
      final key = _getRecordKey(record);

      newRecordData[key] = jsonEncode(record.toJson());
    }

    // 現在のRecordsだけを退避する。
    // その他の設定データは対象に含めない。
    final originalRecords = <String, Object?>{};

    for (final key in prefs.getKeys()) {
      if (key.startsWith(_recordPrefix)) {
        originalRecords[key] = prefs.get(key);
      }
    }

    try {
      // 既存Recordsを削除する。
      for (final key in originalRecords.keys) {
        final removed = await prefs.remove(key);

        if (!removed) {
          final restored = await _restoreOriginalRecords(
            prefs,
            originalRecords,
          );

          if (!restored) {
            throw StateError(
              'Could not restore original records.',
            );
          }

          return false;
        }
      }

      // 新しいRecordsを保存する。
      for (final entry in newRecordData.entries) {
        final saved = await prefs.setString(
          entry.key,
          entry.value,
        );

        if (!saved) {
          final restored = await _restoreOriginalRecords(
            prefs,
            originalRecords,
          );

          if (!restored) {
            throw StateError(
              'Could not restore original records.',
            );
          }

          return false;
        }
      }

      return true;
    } catch (e) {
      // 予期しないエラーが発生した場合も、
      // 変更前のRecordsへの復元を試みる。
      final restored = await _restoreOriginalRecords(
        prefs,
        originalRecords,
      );

      if (!restored) {
        throw StateError(
          'Record replacement failed and '
          'original records could not be fully restored. '
          'Original error: $e',
        );
      }

      rethrow;
    }
  }

  /// 置き換え前のRecordsをSharedPreferencesに復元する。
  ///
  /// Records以外のキーには触れない。
  /// 復元に成功した場合は true を返す。
  Future<bool> _restoreOriginalRecords(
    SharedPreferences prefs,
    Map<String, Object?> originalRecords,
  ) async {
    try {
      // 現在存在するRecordsを削除する。
      final currentKeys = prefs.getKeys().toList();

      for (final key in currentKeys) {
        if (key.startsWith(_recordPrefix)) {
          await prefs.remove(key);
        }
      }

      // 退避しておいたRecordsを元に戻す。
      for (final entry in originalRecords.entries) {
        final key = entry.key;
        final value = entry.value;

        bool restored;

        if (value is String) {
          restored = await prefs.setString(key, value);
        } else if (value is bool) {
          restored = await prefs.setBool(key, value);
        } else if (value is int) {
          restored = await prefs.setInt(key, value);
        } else if (value is double) {
          restored = await prefs.setDouble(key, value);
        } else if (value is List<String>) {
          restored = await prefs.setStringList(key, value);
        } else {
          // SharedPreferencesでサポートされない型の場合。
          return false;
        }

        if (!restored) {
          return false;
        }
      }

      return true;
    } catch (e) {
      return false;
    }
  }
}