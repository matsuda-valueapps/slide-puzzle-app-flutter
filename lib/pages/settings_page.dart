import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../constants/app_colors.dart';
import '../models/app_settings.dart';
import '../services/app_settings_service.dart';
import '../services/record_backup_service.dart';
import '../services/record_service.dart';

/// アプリ全体の設定を変更する画面
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.adMobInitialization,
  });

  /// AdMob SDKの初期化状態
  final Future<bool> adMobInitialization;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AppSettingsService _settingsService =
      AppSettingsService();

  final RecordBackupService _backupService =
      RecordBackupService();

  final RecordService _recordService =
      RecordService();

  // =====================================
  // AdMob バナー広告設定
  // =====================================

  /// バナー広告の表示・非表示設定
  ///
  /// true  : バナー広告を表示する
  /// false : バナー広告を非表示にする
  static const bool _showBannerAd = true;

  /// Google公式テスト用アンカー型アダプティブバナー広告ID
  /// 本番広告ユニットIDには変更しないこと
  static const String _testBannerAdUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  /// 広告読み込み前に確保する最低高さ
  static const double _reservedAdHeight = 50.0;

  /// アンカー型アダプティブバナー広告サイズ
  AnchoredAdaptiveBannerAdSize? _bannerAdSize;

  BannerAd? _bannerAd;

  bool _isBannerAdLoaded = false;

  // =====================================
  // 初期化
  // =====================================

  /// 現在のアプリ設定
  AppSettings _settings = const AppSettings();

  /// アプリのバージョン
  String _appVersion = '';

  /// 設定の読み込み中かどうか
  bool _isLoading = true;

  /// 設定の保存中かどうか
  bool _isSaving = false;

  /// Recordsのエクスポート中かどうか
  bool _isExporting = false;

  /// Recordsのインポート中かどうか
  bool _isImporting = false;

  /// Recordsのバックアップ・復元処理中かどうか
  bool get _isBackupProcessing =>
      _isExporting || _isImporting;

  /// 読み込みエラーメッセージ
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _loadSettings();
    _loadAppVersion();

    // バナー広告が有効な場合のみ読み込む
    if (_showBannerAd) {
      // Settings画面の初期表示後に広告を読み込む
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadBannerAd();
      });
    }
  }

  // =====================================
  // アンカー型アダプティブバナー広告読み込み
  // =====================================

  /// アンカー型アダプティブバナーを読み込む
  Future<void> _loadBannerAd() async {
    if (!mounted || !_showBannerAd) return;

    try {
      // =====================================
      // AdMob SDKの初期化完了を待つ
      // =====================================

      final bool isInitialized =
          await widget.adMobInitialization;

      if (!mounted) return;

      if (!isInitialized) {
        debugPrint(
          'Settings banner ad skipped because AdMob SDK '
          'initialization failed.',
        );
        return;
      }

      // =====================================
      // 画面幅を取得
      // =====================================

      // MediaQueryから端末の画面幅を取得
      // 単位はdp
      final int width =
          MediaQuery.sizeOf(context).width.truncate();

      if (width <= 0) {
        return;
      }

      // =====================================
      // Adaptive Bannerサイズを取得
      // =====================================

      // 画面幅と現在の画面向きに合わせた
      // アンカー型アダプティブバナーサイズを取得
      final AnchoredAdaptiveBannerAdSize? size =
          // ignore: deprecated_member_use
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
        width,
      );

      if (!mounted) return;

      // サイズ取得失敗
      if (size == null) {
        debugPrint(
          'Settings banner ad size could not be obtained.',
        );
        return;
      }

      // =====================================
      // 取得した広告サイズを保存
      // =====================================

      setState(() {
        _bannerAdSize = size;
      });

      // =====================================
      // BannerAd生成
      // =====================================

      final BannerAd bannerAd = BannerAd(
        adUnitId: _testBannerAdUnitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          // ===================================
          // 広告読み込み成功
          // ===================================

          onAdLoaded: (Ad ad) {
            if (!mounted) {
              ad.dispose();
              return;
            }

            setState(() {
              _bannerAd = ad as BannerAd;
              _isBannerAdLoaded = true;
            });

            debugPrint(
              'Settings banner ad loaded successfully.',
            );

            debugPrint(
              'Settings banner ad size: '
              '${size.width} x ${size.height} dp',
            );
          },

          // ===================================
          // 広告読み込み失敗
          // ===================================

          onAdFailedToLoad: (
            Ad ad,
            LoadAdError error,
          ) {
            debugPrint(
              'Settings banner ad failed to load: $error',
            );

            // 失敗した広告を解放
            ad.dispose();

            if (!mounted) return;

            setState(() {
              _bannerAd = null;
              _isBannerAdLoaded = false;

              // 取得済みの広告サイズは維持する
              // 広告枠が突然消えることを防ぐ
            });
          },

          // ===================================
          // 広告クリック
          // ===================================

          onAdClicked: (Ad ad) {
            // 現時点では追加処理なし
          },

          // ===================================
          // 広告表示
          // ===================================

          onAdOpened: (Ad ad) {
            // 現時点では追加処理なし
          },

          // ===================================
          // 広告を閉じた
          // ===================================

          onAdClosed: (Ad ad) {
            // バナー広告では通常使用しない
          },

          // ===================================
          // インプレッション
          // ===================================

          onAdImpression: (Ad ad) {
            // 現時点では追加処理なし
          },
        ),
      );

      // 広告オブジェクトを保存
      _bannerAd = bannerAd;

      // =====================================
      // 広告読み込み開始
      // =====================================

      await bannerAd.load();

      if (!mounted) {
        bannerAd.dispose();
      }
    } catch (e) {
      debugPrint(
        'Settings banner ad initialization failed: $e',
      );

      if (!mounted) return;

      _bannerAd?.dispose();

      setState(() {
        _bannerAd = null;
        _bannerAdSize = null;
        _isBannerAdLoaded = false;
      });
    }
  }

  // =====================================
  // AdMob バナー広告表示
  // =====================================

  /// バナー広告を表示する
  Widget _buildBannerAd() {
    // =====================================
    // 広告サイズ取得前
    // =====================================

    // 広告サイズ取得前も50dpの領域を確保
    if (_bannerAdSize == null) {
      return const SizedBox(
        width: double.infinity,
        height: _reservedAdHeight,
      );
    }

    // =====================================
    // 広告サイズ取得後
    // =====================================

    final double adWidth =
        _bannerAdSize!.width.toDouble();

    final double adHeight =
        _bannerAdSize!.height.toDouble();

    // =====================================
    // 広告読み込み中・読み込み失敗
    // =====================================

    // 広告サイズ分の領域を確保
    if (!_isBannerAdLoaded || _bannerAd == null) {
      return SizedBox(
        width: double.infinity,
        height: adHeight,
      );
    }

    // =====================================
    // 広告読み込み完了後
    // =====================================

    // 画面幅いっぱいの広告コンテナ内に
    // 取得したAdaptive Bannerを表示
    return SizedBox(
      width: double.infinity,
      height: adHeight,
      child: Center(
        child: SizedBox(
          width: adWidth,
          height: adHeight,
          child: AdWidget(
            ad: _bannerAd!,
          ),
        ),
      ),
    );
  }

  // =====================================
  // Dispose
  // =====================================

  @override
  void dispose() {
    // バナー広告のリソースを解放
    _bannerAd?.dispose();

    _bannerAd = null;

    super.dispose();
  }

  // =====================================
  // アプリ設定読み込み
  // =====================================

  /// 保存されているアプリ設定を読み込む
  Future<void> _loadSettings() async {
    try {
      final settings =
          await _settingsService.loadSettings();

      if (!mounted) {
        return;
      }

      setState(() {
        _settings = settings;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load settings.';
      });

      debugPrint('Settings loading error: $e');
    }
  }

  /// アプリのバージョンを取得する
  Future<void> _loadAppVersion() async {
    try {
      final packageInfo =
          await PackageInfo.fromPlatform();

      if (!mounted) {
        return;
      }

      setState(() {
        _appVersion = packageInfo.version;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _appVersion = 'Unknown';
      });

      debugPrint('App version loading error: $e');
    }
  }

  // =====================================
  // Sound Effects 設定
  // =====================================

  /// Sound Effects の設定を変更・保存する
  Future<void> _updateSoundEffects(bool enabled) async {
    if (_isSaving ||
        _isLoading ||
        _isBackupProcessing) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final success =
          await _settingsService.saveSoundEffectsEnabled(
        enabled,
      );

      if (!mounted) {
        return;
      }

      if (success) {
        setState(() {
          _settings = _settings.copyWith(
            soundEffectsEnabled: enabled,
          );
        });
      } else {
        _showErrorMessage(
          'Could not save Sound Effects setting.',
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Could not save Sound Effects setting.',
      );

      debugPrint('Sound Effects saving error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // =====================================
  // Vibration 設定
  // =====================================

  /// Vibration の設定を変更・保存する
  Future<void> _updateVibration(bool enabled) async {
    if (_isSaving ||
        _isLoading ||
        _isBackupProcessing) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final success =
          await _settingsService.saveVibrationEnabled(
        enabled,
      );

      if (!mounted) {
        return;
      }

      if (success) {
        setState(() {
          _settings = _settings.copyWith(
            vibrationEnabled: enabled,
          );
        });
      } else {
        _showErrorMessage(
          'Could not save Vibration setting.',
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Could not save Vibration setting.',
      );

      debugPrint('Vibration saving error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // =====================================
  // Records エクスポート
  // =====================================

  /// RecordsをJSONファイルにエクスポートする
  Future<void> _exportRecords() async {
    if (_isBackupProcessing ||
        _isSaving ||
        _isLoading) {
      return;
    }

    setState(() {
      _isExporting = true;
    });

    try {
      final savedUri =
          await _backupService.exportRecords();

      if (!mounted) {
        return;
      }

      // ファイル選択画面でキャンセルされた場合
      if (savedUri == null) {
        return;
      }

      _showSuccessMessage(
        'Records exported successfully.',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Could not export Records.',
      );

      debugPrint('Records export error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  // =====================================
  // Records インポート
  // =====================================

  /// Recordsのインポートを実行する
  Future<void> _importRecords() async {
    if (_isBackupProcessing ||
        _isSaving ||
        _isLoading) {
      return;
    }

    setState(() {
      _isImporting = true;
    });

    try {
      // JSONファイルを選択して読み込む
      // この段階では現在のRecordsは変更されない
      final records =
          await _backupService.importRecords();

      if (!mounted) {
        return;
      }

      // ファイル選択がキャンセルされた場合
      if (records == null) {
        return;
      }

      // 復元前の確認ダイアログ
      final shouldImport =
          await _showImportConfirmationDialog();

      if (!mounted) {
        return;
      }

      // キャンセルされた場合は何も変更しない
      if (shouldImport != true) {
        return;
      }

      // 現在のRecordsをバックアップ内のRecordsに置き換える
      final success =
          await _recordService.replaceAllRecords(records);

      if (!mounted) {
        return;
      }

      if (success) {
        _showSuccessMessage(
          '${records.length} Records imported successfully.',
        );
      } else {
        _showErrorMessage(
          'Could not import Records. '
          'Your existing Records may not have been restored.',
        );
      }
    } on FormatException catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Invalid backup file. '
        'Please select a valid Records backup.',
      );

      debugPrint('Records import format error: $e');
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Could not import Records.',
      );

      debugPrint('Records import error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }

  // =====================================
  // Records 復元確認ダイアログ
  // =====================================

  /// Recordsの復元前に確認ダイアログを表示する
  Future<bool?> _showImportConfirmationDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: AppColors.primary,
                width: 2.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // タイトル
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.file_download_outlined,
                      size: 32,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Import Records',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // 区切り線
                Container(
                  width: double.infinity,
                  height: 1,
                  color: AppColors.primary,
                ),

                const SizedBox(height: 28),

                // 確認メッセージ
                const Text(
                  'Replace all current Records '
                  'with backup Records?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 24),

                // 注意メッセージ
                const Text(
                  'This cannot be undone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 32),

                // Cancel / Import ボタン
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 64,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(
                              dialogContext,
                            ).pop(false);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(
                              color: AppColors.primary,
                              width: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 16),

                    Expanded(
                      child: SizedBox(
                        height: 64,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(
                              dialogContext,
                            ).pop(true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                AppColors.primaryLight,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Import',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =====================================
  // メッセージ表示
  // =====================================

  /// エラーメッセージを表示する
  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.cardBackground,
      ),
    );
  }

  /// 成功メッセージを表示する
  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.cardBackground,
      ),
    );
  }

  // =====================================
  // 設定項目のカード
  // =====================================

  /// 設定項目のカード
  Widget _buildSettingCard({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 28,
            color: AppColors.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.primaryLight,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: AppColors.border,
          ),
        ],
      ),
    );
  }

  // =====================================
  // App Version
  // =====================================

  /// App Version のカード
  Widget _buildVersionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: 28,
            color: AppColors.primary,
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'App Version',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            _appVersion.isEmpty ? 'Loading...' : _appVersion,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // Backup / Restore Records
  // =====================================

  /// Save Records / Restore Records のカード
  Widget _buildBackupActionCard({
    required IconData icon,
    required String title,
    required VoidCallback? onTap,
    required bool isLoading,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 28,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                // 実行中のカードだけロード中マークを表示
                if (isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                else
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.primary,
                    size: 24,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // 設定読み込みエラー表示
  // =====================================

  /// 設定読み込みエラー表示
  Widget _buildErrorMessage() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 40,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            size: 48,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 16),
          Text(
            _errorMessage ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _loadSettings,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  // =====================================
  // Build
  // =====================================

  @override
  Widget build(BuildContext context) {
    final isBusy =
        _isSaving || _isBackupProcessing;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 60,
                  ),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_errorMessage != null)
                _buildErrorMessage()
              else ...[
                // App Version
                _buildVersionCard(),

                const SizedBox(height: 12),

                // Sound Effects
                _buildSettingCard(
                  icon: Icons.volume_up_outlined,
                  title: 'Sound Effects',
                  value: _settings.soundEffectsEnabled,
                  onChanged: isBusy
                      ? null
                      : _updateSoundEffects,
                ),

                const SizedBox(height: 12),

                // Vibration
                _buildSettingCard(
                  icon: Icons.vibration,
                  title: 'Vibration',
                  value: _settings.vibrationEnabled,
                  onChanged: isBusy
                      ? null
                      : _updateVibration,
                ),

                const SizedBox(height: 12),

                // Save Records
                _buildBackupActionCard(
                  icon: Icons.file_upload_outlined,
                  title: 'Save Records',
                  onTap: isBusy
                      ? null
                      : _exportRecords,
                  isLoading: _isExporting,
                ),

                const SizedBox(height: 12),

                // Restore Records
                _buildBackupActionCard(
                  icon: Icons.file_download_outlined,
                  title: 'Restore Records',
                  onTap: isBusy
                      ? null
                      : _importRecords,
                  isLoading: _isImporting,
                ),
              ],
            ],
          ),
        ),
      ),

      // =====================================
      // AdMob バナー広告
      // =====================================

      // trueの場合のみ広告領域を表示
      // falseの場合は広告領域自体を表示しない
      bottomNavigationBar: _showBannerAd
          ? SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: _buildBannerAd(),
              ),
            )
          : null,
    );
  }
}