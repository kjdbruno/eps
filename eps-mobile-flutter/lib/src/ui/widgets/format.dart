import 'package:intl/intl.dart';

import '../../l10n/lang.dart';

final _dateFmt = DateFormat('MMM dd, yyyy hh:mm a');
final _shortFmt = DateFormat('MMM d, y');

/// A short date for a small label ("Sep 9, 2026"), where the full date and time would not fit.
String shortDate(DateTime? d) => d == null ? '' : _shortFmt.format(d);

String formatDate(DateTime? d) => d == null ? '' : _dateFmt.format(d);

String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return tr('just now');
  if (diff.inMinutes < 60) return tr('{n}m ago', {'n': diff.inMinutes});
  if (diff.inHours < 24) return tr('{n}h ago', {'n': diff.inHours});
  if (diff.inDays < 7) return tr('{n}d ago', {'n': diff.inDays});
  return _dateFmt.format(d);
}
