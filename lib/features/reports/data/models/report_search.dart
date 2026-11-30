import '../../../../core/data/prefix_search.dart';
import 'blacklist_report.dart';

abstract final class ReportSearch {
  static final RegExp _codePrefix = RegExp(r'^rpt[\s-]*', caseSensitive: false);
  static final RegExp _digits = RegExp(r'^\d+$');

  static String normalize(String term) => PrefixSearch.normalize(term);

  static bool isActive(String term) {
    final String text = normalize(term);
    return reportNumberFor(text) != null || PrefixSearch.isActive(text);
  }

  static int? reportNumberFor(String term) {
    final String text = normalize(term).replaceFirst(_codePrefix, '');
    return _digits.hasMatch(text) ? int.tryParse(text) : null;
  }

  static List<String> shopNamePrefixesFor(String term) {
    final String text = normalize(term);
    return PrefixSearch.isActive(text)
        ? PrefixSearch.nameVariants(text)
        : const [];
  }

  static bool matches(BlacklistReport report, String term) {
    final String text = normalize(term);
    return report.reportNumber == reportNumberFor(text) ||
        PrefixSearch.startsWithIgnoringCase(report.shopName, text);
  }
}
