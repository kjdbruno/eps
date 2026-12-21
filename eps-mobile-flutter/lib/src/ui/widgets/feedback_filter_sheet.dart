import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import 'filter_sheet.dart';
import 'format.dart';

/// Which feedback: any status, one still being worked on, a finished one...
enum FeedbackStatus { any, inProgress, completed, cancelled }

/// When it was filed.
enum FiledWithin { any, week, month, year, custom }

const _statusLabels = {
  FeedbackStatus.any: 'All',
  FeedbackStatus.inProgress: 'In progress',
  FeedbackStatus.completed: 'Completed',
  FeedbackStatus.cancelled: 'Cancelled',
};

const _filedLabels = {
  FiledWithin.any: 'Any time',
  FiledWithin.week: 'Past 7 days',
  FiledWithin.month: 'Past 30 days',
  FiledWithin.year: 'This year',
  FiledWithin.custom: 'Choose dates',
};

/// The advanced filter of the feedback feed.
class FeedbackFilter {
  const FeedbackFilter({
    this.status = FeedbackStatus.any,
    this.filed = FiledWithin.any,
    this.range,
    this.office,
    this.oldestFirst = false,
  });

  final FeedbackStatus status;
  final FiledWithin filed;

  /// The dates picked, when [filed] is custom.
  final DateTimeRange? range;
  final String? office;
  final bool oldestFirst;

  int get count => chips().length;

  FeedbackFilter copyWith({
    FeedbackStatus? status,
    FiledWithin? filed,
    DateTimeRange? range,
    String? Function()? office,
    bool? oldestFirst,
  }) =>
      FeedbackFilter(
        status: status ?? this.status,
        filed: filed ?? this.filed,
        range: range ?? this.range,
        office: office == null ? this.office : office(),
        oldestFirst: oldestFirst ?? this.oldestFirst,
      );

  String get _filedLabel => filed == FiledWithin.custom && range != null
      ? '${shortDate(range!.start)} - ${shortDate(range!.end)}'
      : tr(_filedLabels[filed]!);

  /// What is narrowing or reordering the feed, each with the filter that is left without it.
  List<(String, FeedbackFilter)> chips() => [
        if (status != FeedbackStatus.any)
          (tr(_statusLabels[status]!), copyWith(status: FeedbackStatus.any)),
        if (filed != FiledWithin.any)
          (_filedLabel, copyWith(filed: FiledWithin.any)),
        if (office != null) (office!, copyWith(office: () => null)),
        if (oldestFirst) (tr('Oldest first'), copyWith(oldestFirst: false)),
      ];

  bool _inDates(DateTime? d) {
    if (filed == FiledWithin.any) return true;
    if (d == null) return false;
    final at = d.toLocal();
    final now = DateTime.now();
    switch (filed) {
      case FiledWithin.any:
        return true;
      case FiledWithin.week:
        return at.isAfter(now.subtract(const Duration(days: 7)));
      case FiledWithin.month:
        return at.isAfter(now.subtract(const Duration(days: 30)));
      case FiledWithin.year:
        return at.year == now.year;
      case FiledWithin.custom:
        final r = range;
        if (r == null) return true;
        final end = DateTime(r.end.year, r.end.month, r.end.day + 1);
        return !at.isBefore(r.start) && at.isBefore(end);
    }
  }

  bool _hasStatus(String s) {
    switch (status) {
      case FeedbackStatus.any:
        return true;
      case FeedbackStatus.inProgress:
        return s != 'completed' && s != 'cancelled';
      case FeedbackStatus.completed:
        return s == 'completed';
      case FeedbackStatus.cancelled:
        return s == 'cancelled';
    }
  }

  /// [all] narrowed by this filter and by what is typed in the search, newest first unless
  /// asked otherwise. [query] is lower-cased.
  List<Complaint> apply(List<Complaint> all, String query) {
    final out = all.where((c) {
      if (!_hasStatus(c.status) || !_inDates(c.createdAt)) return false;
      if (office != null && !c.offices.any((o) => o.label == office)) {
        return false;
      }
      if (query.isEmpty) return true;
      return c.referenceNo.toLowerCase().contains(query) ||
          c.content.toLowerCase().contains(query) ||
          c.offices.any((o) => o.label.toLowerCase().contains(query));
    }).toList();
    final none = DateTime(0);
    out.sort((a, b) => (b.createdAt ?? none).compareTo(a.createdAt ?? none));
    return oldestFirst ? out.reversed.toList() : out;
  }
}

/// Opens the advanced filter. Answers the new filter, or null when it is closed without applying.
Future<FeedbackFilter?> showFeedbackFilter(
  BuildContext context,
  FeedbackFilter current,
  List<Complaint> all,
  String query,
) {
  final offices = {
    for (final c in all)
      for (final o in c.offices) o.label,
  }.toList()
    ..sort();

  return showFilterSheet<FeedbackFilter>(
    context,
    title: tr('Filter feedback'),
    current: current,
    cleared: const FeedbackFilter(),
    count: (f) => f.apply(all, query).length,
    groups: (context, f, set) {
      Future<void> pickDates() async {
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          initialDateRange: f.range,
        );
        if (picked == null || !context.mounted) return;
        set(f.copyWith(filed: FiledWithin.custom, range: picked));
      }

      return [
        FilterGroup('Status', [
          for (final s in FeedbackStatus.values)
            FilterChoice(
              tr(_statusLabels[s]!),
              f.status == s,
              () => set(f.copyWith(status: s)),
            ),
        ]),
        FilterGroup('Date filed', [
          for (final d in FiledWithin.values)
            FilterChoice(
              f.filed == d ? f._filedLabel : tr(_filedLabels[d]!),
              f.filed == d,
              d == FiledWithin.custom
                  ? pickDates
                  : () => set(f.copyWith(filed: d)),
            ),
        ]),
        if (offices.isNotEmpty)
          FilterGroup('Office', [
            FilterChoice(
              tr('Any office'),
              f.office == null,
              () => set(f.copyWith(office: () => null)),
            ),
            for (final o in offices)
              FilterChoice(
                o,
                f.office == o,
                () => set(f.copyWith(office: () => o)),
              ),
          ]),
        FilterGroup('Sort', [
          FilterChoice(
            tr('Newest first'),
            !f.oldestFirst,
            () => set(f.copyWith(oldestFirst: false)),
          ),
          FilterChoice(
            tr('Oldest first'),
            f.oldestFirst,
            () => set(f.copyWith(oldestFirst: true)),
          ),
        ]),
      ];
    },
  );
}
