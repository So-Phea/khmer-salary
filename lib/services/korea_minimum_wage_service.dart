class StatutoryWageInfo {
  final int year;
  final double hourlyWon;
  final String noticeKo;
  final String summaryKm;

  const StatutoryWageInfo({
    required this.year,
    required this.hourlyWon,
    required this.noticeKo,
    required this.summaryKm,
  });

  double get otHourlyWon => (hourlyWon * 1.5).roundToDouble();
  double get monthlyStandard209Won => (hourlyWon * 209).roundToDouble();
}

class KoreaMinimumWageService {
  static const Map<int, StatutoryWageInfo> _wagesByYear = {
    2020: StatutoryWageInfo(
      year: 2020,
      hourlyWon: 8590,
      noticeKo: '고용노동부 고시 제2019-43호',
      summaryKm: 'ឆ្នាំ ២០២០: ៨,៥៩០ វ៉ុន/ម៉ោង (OT: ១២,៨៨៥ វ៉ុន)',
    ),
    2021: StatutoryWageInfo(
      year: 2021,
      hourlyWon: 8720,
      noticeKo: '고용노동부 고시 제2020-111호',
      summaryKm: 'ឆ្នាំ ២០២១: ៨,៧២០ វ៉ុន/ម៉ោង (OT: ១៣,០៨០ វ៉ុន)',
    ),
    2022: StatutoryWageInfo(
      year: 2022,
      hourlyWon: 9160,
      noticeKo: '고용노동부 고시 제2021-75호',
      summaryKm: 'ឆ្នាំ ២០២២: ៩,១៦០ វ៉ុន/ម៉ោង (OT: ១៣,៧៤០ វ៉ុន)',
    ),
    2023: StatutoryWageInfo(
      year: 2023,
      hourlyWon: 9620,
      noticeKo: '고용노동부 고시 제2022-67호',
      summaryKm: 'ឆ្នាំ ២០២៣: ៩,៦២០ វ៉ុន/ម៉ោង (OT: ១៤,៤៣០ វ៉ុន)',
    ),
    2024: StatutoryWageInfo(
      year: 2024,
      hourlyWon: 9860,
      noticeKo: '고용노동부 고시 제2023-43호',
      summaryKm: 'ឆ្នាំ ២០២៤: ៩,៨៦០ វ៉ុន/ម៉ោង (OT: ១៤,៧៩០ វ៉ុន)',
    ),
    2025: StatutoryWageInfo(
      year: 2025,
      hourlyWon: 10030,
      noticeKo: '고용노동부 고시 제2024-58호',
      summaryKm: 'ឆ្នាំ ២០២៥: ១០,០៣០ វ៉ុន/ម៉ោង (OT: ១៥,០៤៥ វ៉ុន - លើស ១ម៉ឺនវ៉ុន)',
    ),
    2026: StatutoryWageInfo(
      year: 2026,
      hourlyWon: 10320,
      noticeKo: '고용노동부 최저임금 고시 (2026)',
      summaryKm: 'ឆ្នាំ ២០២៦: ១០,៣២០ វ៉ុន/ម៉ោង (OT: ១៥,៤៨០ វ៉ុន)',
    ),
    2027: StatutoryWageInfo(
      year: 2027,
      hourlyWon: 10700,
      noticeKo: '고용노동부 최저임금 기준 (2027)',
      summaryKm: 'ឆ្នាំ ២០២៧: ១០,៧០០ វ៉ុន/ម៉ោង (OT: ១៦,០៥០ វ៉ុន)',
    ),
  };

  static List<int> get supportedYears => _wagesByYear.keys.toList()..sort((a, b) => b.compareTo(a));

  static StatutoryWageInfo getWageInfo(int year) {
    if (_wagesByYear.containsKey(year)) {
      return _wagesByYear[year]!;
    }
    if (year > 2027) return _wagesByYear[2027]!;
    if (year < 2020) return _wagesByYear[2020]!;
    return _wagesByYear[2026]!;
  }

  static double getHourlyRate(int year) => getWageInfo(year).hourlyWon;
  static double getOtHourlyRate(int year) => getWageInfo(year).otHourlyWon;
}
