import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import '../models/puzzle_record.dart';
import 'record_service.dart';

/// RecordsのJSONバックアップ・復元を管理するService。
///
/// ・保存済みRecordsをJSONファイルとして書き出す
/// ・JSONファイルを読み込む
/// ・バックアップファイルの形式と内容を検証する
/// ・検証済みRecordsを呼び出し元へ返す
///
/// このServiceでは、既存Recordsの削除・置き換えは行わない。
class RecordBackupService {
  final RecordService _recordService = RecordService();

  /// バックアップファイルのアプリ識別子
  static const String _appId = 'slide_puzzle_app';

  /// バックアップファイル形式のバージョン
  static const int _formatVersion = 1;

  /// JSONバックアップファイルを保存する
  ///
  /// 戻り値：
  /// ・保存成功：保存先のUri
  /// ・キャンセル：null
  Future<Uri?> exportRecords() async {
    // 保存されているすべてのRecordsを取得
    final records = await _recordService.getAllRecords();

    // バックアップデータを作成
    final backupData = {
      'appId': _appId,
      'formatVersion': _formatVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'recordCount': records.length,
      'records': records.map((record) => record.toJson()).toList(),
    };

    // JSON形式に変換
    final jsonString = const JsonEncoder.withIndent(
      '  ',
    ).convert(backupData);

    // UTF-8のバイトデータに変換
    final bytes = utf8.encode(jsonString);

    // 保存ファイル名を作成
    final now = DateTime.now();
    final fileName =
        'ritzy_slide_puzzle_records_'
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}'
        '.json';

    // 保存先を選択してJSONファイルを書き出す
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Export Records',
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/json',
    );

    // 保存がキャンセルされた場合はnullを返す
    return savedUri;
  }

  /// JSONバックアップファイルを読み込む
  ///
  /// 戻り値：
  /// ・読み込み成功：検証済みRecords
  /// ・キャンセル：null
  ///
  /// 不正なファイルの場合はFormatExceptionを発生させる。
  ///
  /// このメソッドでは既存Recordsを変更しない。
  Future<List<PuzzleRecord>?> importRecords() async {
    // JSONファイルを1つ選択
    final selectedFile = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );

    // ファイル選択がキャンセルされた場合
    if (selectedFile == null) {
      return null;
    }

    // ファイル名の拡張子を確認
    if (!selectedFile.name.toLowerCase().endsWith('.json')) {
      throw const FormatException(
        'The selected file is not a JSON file.',
      );
    }

    // ファイルのバイトデータを読み込む
    final bytes = await selectedFile.readAsBytes();

    if (bytes.isEmpty) {
      throw const FormatException(
        'The selected file is empty.',
      );
    }

    // UTF-8形式の文字列に変換
    final jsonString = utf8.decode(bytes);

    // JSONを解析
    final dynamic decoded;

    try {
      decoded = jsonDecode(jsonString);
    } on FormatException {
      throw const FormatException(
        'The selected file contains invalid JSON data.',
      );
    }

    // トップレベルがMap形式か確認
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid backup file format.',
      );
    }

    // バックアップファイルの内容を検証
    return _validateBackupData(decoded);
  }

  /// バックアップデータを検証してRecordsに変換する
  List<PuzzleRecord> _validateBackupData(
    Map<String, dynamic> backupData,
  ) {
    // アプリ識別子を確認
    if (backupData['appId'] != _appId) {
      throw const FormatException(
        'This backup file belongs to another application.',
      );
    }

    // バックアップ形式のバージョンを確認
    if (backupData['formatVersion'] != _formatVersion) {
      throw const FormatException(
        'Unsupported backup file version.',
      );
    }

    // バックアップ作成日時を確認
    final createdAt = backupData['createdAt'];

    if (createdAt is! String) {
      throw const FormatException(
        'Invalid backup creation date.',
      );
    }

    try {
      DateTime.parse(createdAt);
    } on FormatException {
      throw const FormatException(
        'Invalid backup creation date.',
      );
    }

    // 記録数を確認
    final recordCount = backupData['recordCount'];

    if (recordCount is! int || recordCount < 0) {
      throw const FormatException(
        'Invalid record count.',
      );
    }

    // Recordsの配列を確認
    final recordsData = backupData['records'];

    if (recordsData is! List) {
      throw const FormatException(
        'Invalid records data.',
      );
    }

    // 記録数と実際の配列数を確認
    if (recordCount != recordsData.length) {
      throw const FormatException(
        'The record count does not match the backup data.',
      );
    }

    // すべてのRecordsを検証・変換
    final records = <PuzzleRecord>[];

    // 重複記録を検出するためのSet
    final recordKeys = <String>{};

    for (final recordData in recordsData) {
      // 個々の記録がMap形式か確認
      if (recordData is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid record data.',
        );
      }

      try {
        // PuzzleRecordに変換
        final record = PuzzleRecord.fromJson(
          recordData,
        );

        // 重複する記録キーを確認
        if (!recordKeys.add(record.recordKey)) {
          throw FormatException(
            'Duplicate record found: ${record.recordKey}',
          );
        }

        records.add(record);
      } on FormatException {
        rethrow;
      } on TypeError {
        throw const FormatException(
          'Invalid record data type.',
        );
      } on ArgumentError {
        throw const FormatException(
          'Invalid record values.',
        );
      }
    }

    // すべての検証が成功した場合のみ返す
    return records;
  }
}