import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ExchangeRateResult {
  final double krwToKhr;
  final double krwToUsd;
  final double krwToThb;
  final String lastUpdated;
  final bool isLive;

  const ExchangeRateResult({
    required this.krwToKhr,
    required this.krwToUsd,
    this.krwToThb = 0.025,
    required this.lastUpdated,
    required this.isLive,
  });

  /// 10,000 KRW in KHR (e.g., 31,067)
  int get tenThousandWonToKhr => (krwToKhr * 10000).round();

  /// 1 USD in KRW (e.g., 1,325)
  int get oneUsdToWon => krwToUsd > 0 ? (1.0 / krwToUsd).round() : 1350;

  /// 10,000 KRW in THB (e.g., 250)
  int get tenThousandWonToThb => (krwToThb * 10000).round();

  String get formattedKhrRate => krwToKhr.toStringAsFixed(2);
  String get formattedTenThousandWonToKhr {
    return tenThousandWonToKhr.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
  }

  String get formattedOneUsdToWon {
    return oneUsdToWon.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
  }
}

class ExchangeRateService {
  static const String _kKhrKey = 'pref_krw_to_khr_rate';
  static const String _kUsdKey = 'pref_krw_to_usd_rate';
  static const String _kThbKey = 'pref_krw_to_thb_rate';
  static const String _kLastUpdatedKey = 'pref_exchange_last_updated';

  static double tenThousandWonToKhr(double krwToKhrRate) => krwToKhrRate * 10000;
  static double oneUsdToWon(double krwToUsdRate) =>
      krwToUsdRate > 0 ? (1.0 / krwToUsdRate) : 1350.0;
  static double tenThousandWonToThb(double krwToThbRate) => krwToThbRate * 10000;

  static Future<ExchangeRateResult> getCachedRates() async {
    final prefs = await SharedPreferences.getInstance();
    final khr = prefs.getDouble(_kKhrKey) ?? 3.00;
    final usd = prefs.getDouble(_kUsdKey) ?? (1.0 / 1350.0);
    final thb = prefs.getDouble(_kThbKey) ?? 0.025;
    final updated = prefs.getString(_kLastUpdatedKey) ?? 'Offline';
    return ExchangeRateResult(
      krwToKhr: khr,
      krwToUsd: usd,
      krwToThb: thb,
      lastUpdated: updated,
      isLive: false,
    );
  }

  static Future<ExchangeRateResult> fetchLiveRates() async {
    final urls = [
      'https://open.er-api.com/v6/latest/KRW',
      'https://api.exchangerate-api.com/v4/latest/KRW',
    ];

    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 7));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final rates = data['rates'] as Map<String, dynamic>?;
          if (rates != null) {
            final khr = (rates['KHR'] as num?)?.toDouble() ?? 3.00;
            final usd = (rates['USD'] as num?)?.toDouble() ?? (1.0 / 1350.0);
            final thb = (rates['THB'] as num?)?.toDouble() ?? 0.025;
            final now = DateTime.now();
            final stamp =
                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
            await _persistRates(khr, usd, thb, stamp);
            return ExchangeRateResult(
              krwToKhr: khr,
              krwToUsd: usd,
              krwToThb: thb,
              lastUpdated: stamp,
              isLive: true,
            );
          }
        }
      } catch (_) {
        // Fallback to next URL or cached rate
      }
    }

    return getCachedRates();
  }

  /// Intelligently parses user inputs:
  /// - If user enters 31000 for 10k KRW -> translates to 3.10 KRW to KHR
  /// - If user enters 3.10 -> accepts directly as 3.10
  /// - If user enters 1325 for $1 USD -> translates to 1/1325 = 0.0007547
  /// - If user enters 0.00075 -> accepts directly
  /// - If user enters 250 for 10k KRW -> translates to 0.025 KRW to THB
  static Future<ExchangeRateResult> saveManualRates(
      double rawKhr, double rawUsd,
      [double? rawThb]) async {
    double finalKhr = rawKhr;
    if (rawKhr > 100) {
      finalKhr = rawKhr / 10000.0;
    }

    double finalUsd = rawUsd;
    if (rawUsd > 10) {
      finalUsd = 1.0 / rawUsd;
    }

    final prefs = await SharedPreferences.getInstance();
    double finalThb = rawThb ?? (prefs.getDouble(_kThbKey) ?? 0.025);
    if (rawThb != null && rawThb > 1) {
      finalThb = rawThb / 10000.0;
    }

    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} (Manual)';
    await _persistRates(finalKhr, finalUsd, finalThb, stamp);
    return ExchangeRateResult(
      krwToKhr: finalKhr,
      krwToUsd: finalUsd,
      krwToThb: finalThb,
      lastUpdated: stamp,
      isLive: true,
    );
  }

  static Future<void> _persistRates(
      double khr, double usd, double thb, String stamp) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kKhrKey, khr);
    await prefs.setDouble(_kUsdKey, usd);
    await prefs.setDouble(_kThbKey, thb);
    await prefs.setString(_kLastUpdatedKey, stamp);
  }
}
