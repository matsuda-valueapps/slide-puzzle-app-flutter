import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../constants/app_colors.dart';
import '../widgets/game_button.dart';

/// アプリのホーム画面
class HomePage extends StatefulWidget {
  /// New Game ボタンの処理
  final VoidCallback onNewGame;

  /// Continue ボタンの処理
  final VoidCallback onContinue;

  /// Records ボタンの処理
  final VoidCallback onRecords;

  /// Settings ボタンの処理
  final VoidCallback onSettings;

  /// AdMob SDKの初期化完了通知
  final Future<bool> adMobInitialization;

  const HomePage({
    super.key,
    required this.onNewGame,
    required this.onContinue,
    required this.onRecords,
    required this.onSettings,
    required this.adMobInitialization,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // =====================================
  // AdMob バナー広告設定
  // =====================================

  // バナー広告の表示・非表示設定
  //
  // true  : バナー広告を表示する
  // false : バナー広告を非表示にする
  static const bool _showBannerAd = true;

  // Google公式テスト用アンカー型アダプティブバナー広告ID
  // 本番広告ユニットIDには変更しないこと
  static const String _testBannerAdUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  // 広告読み込み前に確保する最低高さ
  static const double _reservedAdHeight = 50.0;

  // アンカー型アダプティブバナー広告サイズ
  AnchoredAdaptiveBannerAdSize? _bannerAdSize;

  BannerAd? _bannerAd;

  bool _isBannerAdLoaded = false;

  // =====================================
  // 初期化
  // =====================================

  @override
  void initState() {
    super.initState();

    // バナー広告が有効な場合のみ読み込む
    if (_showBannerAd) {
      // Home画面の初期表示後に広告を読み込む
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
      // AdMob SDK初期化完了を待機
      // =====================================

      // main.dartで開始したAdMob SDKの初期化完了を待つ
      final bool isInitialized =
          await widget.adMobInitialization;

      if (!mounted) return;

      // 初期化に失敗した場合は広告を読み込まない
      if (!isInitialized) {
        debugPrint(
          'Home banner ad skipped because AdMob SDK '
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
          'Home banner ad size could not be obtained.',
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
              'Home banner ad loaded successfully.',
            );

            debugPrint(
              'Home banner ad size: '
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
              'Home banner ad failed to load: $error',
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
        'Home banner ad initialization failed: $e',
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
  // アプリ終了確認ダイアログ
  // =====================================

  /// アプリ終了確認ダイアログを表示する
  Future<void> _showExitDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.buttonPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(
              color: AppColors.primary,
              width: 2.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ダイアログタイトル
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.exit_to_app_rounded,
                      color: AppColors.primary,
                      size: 30,
                    ),
                    const SizedBox(width: 14),
                    const Flexible(
                      child: Text(
                        'Exit Game',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 区切り線
                Container(
                  height: 1.5,
                  color: AppColors.primary.withValues(alpha: 0.65),
                ),

                const SizedBox(height: 24),

                // 確認メッセージ
                const Text(
                  'Exit the game?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 28),

                // Cancel・Exitボタン
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(
                            color: AppColors.primary,
                            width: 2,
                          ),
                          minimumSize: const Size(0, 58),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          SystemNavigator.pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryLight,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(0, 58),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'Exit',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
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
  // Build
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      // Androidの戻る操作でホーム画面を直接終了させない
      canPop: false,

      // 戻る操作が行われたときに終了確認を表示
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }

        _showExitDialog(context);
      },

      child: Scaffold(
        // Game Settings画面と同じ背景色
        backgroundColor: AppColors.background,

        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 32,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 420,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 写真を9分割したスライドパズルロゴ
                            const _SlidePuzzleLogo(),

                            const SizedBox(height: 28),

                            // アプリタイトル
                            const Text(
                              'Ritzy Slide Puzzle',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                                letterSpacing: 0.3,
                              ),
                            ),

                            // アプリ名とボタンの間隔を縮小
                            const SizedBox(height: 32),

                            // New Game
                            GameButton(
                              text: 'New Game',
                              icon: Icons.play_arrow_rounded,
                              height: 58,
                              fontSize: 18,
                              backgroundColor: AppColors.buttonPrimary,
                              textColor: AppColors.primary,
                              borderColor: AppColors.primary,
                              onPressed: widget.onNewGame,
                            ),

                            const SizedBox(height: 16),

                            // Continue
                            GameButton(
                              text: 'Continue',
                              icon: Icons.restore_rounded,
                              height: 58,
                              fontSize: 18,
                              backgroundColor: AppColors.buttonPrimary,
                              textColor: AppColors.primary,
                              borderColor: AppColors.primary,
                              onPressed: widget.onContinue,
                            ),

                            const SizedBox(height: 16),

                            // Records
                            GameButton(
                              text: 'Records',
                              icon: Icons.emoji_events_outlined,
                              height: 58,
                              fontSize: 18,
                              backgroundColor: AppColors.buttonPrimary,
                              textColor: AppColors.primary,
                              borderColor: AppColors.primary,
                              onPressed: widget.onRecords,
                            ),

                            const SizedBox(height: 16),

                            // Settings
                            GameButton(
                              text: 'Settings',
                              icon: Icons.settings_outlined,
                              height: 58,
                              fontSize: 18,
                              backgroundColor: AppColors.buttonPrimary,
                              textColor: AppColors.primary,
                              borderColor: AppColors.primary,
                              onPressed: widget.onSettings,
                            ),

                            const SizedBox(height: 32),

                            // フッター
                            const Text(
                              'Ritzy Slide Puzzle',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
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
      ),
    );
  }
}

/// 写真を3×3に分割したスライドパズルロゴ
///
/// picture_001.jpgを使用し、
/// 9マスすべてに写真が表示されるロゴにする。
class _SlidePuzzleLogo extends StatelessWidget {
  const _SlidePuzzleLogo();

  @override
  Widget build(BuildContext context) {
    // ロゴサイズを144から180に拡大
    const double logoSize = 180;

    return Align(
      alignment: Alignment.center,
      child: Container(
        width: logoSize,
        height: logoSize,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,

          // 角丸なしの四角い外枠
          border: Border.all(
            color: AppColors.primary,
            width: 2.5,
          ),

          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Pictureモードで使用している画像
            // 角丸なしで表示
            Image.asset(
              'assets/images/picture_001.jpg',
              fit: BoxFit.cover,
            ),

            // 3×3のパズル盤面の区切り線
            CustomPaint(
              painter: _PuzzleLogoGridPainter(),
              child: const SizedBox.expand(),
            ),
          ],
        ),
      ),
    );
  }
}

/// ロゴ上に3×3の区切り線を描画する
class _PuzzleLogoGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppColors.background.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    // 縦方向の区切り線
    for (int i = 1; i < 3; i++) {
      final double x = size.width * i / 3;

      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }

    // 横方向の区切り線
    for (int i = 1; i < 3; i++) {
      final double y = size.height * i / 3;

      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
    covariant _PuzzleLogoGridPainter oldDelegate,
  ) {
    return false;
  }
}