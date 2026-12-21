import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import 'filter_sheet.dart';

/// The filter of discussions and surveys: open or closed, whether the citizen has answered
/// (surveys only), and the order.
class OpenFilter {
  const OpenFilter({this.open, this.answered, this.oldestFirst = false});

  /// Null shows both.
  final bool? open;
  final bool? answered;

  /// The server lists the open ones first, newest first; this puts the oldest first, still with
  /// the open ones on top.
  final bool oldestFirst;

  OpenFilter copyWith({
    bool? Function()? open,
    bool? Function()? answered,
    bool? oldestFirst,
  }) =>
      OpenFilter(
        open: open == null ? this.open : open(),
        answered: answered == null ? this.answered : answered(),
        oldestFirst: oldestFirst ?? this.oldestFirst,
      );

  /// What is narrowing or reordering the list, each with the filter that is left without it.
  List<(String, OpenFilter)> chips() => [
        if (open != null)
          (tr(open! ? 'Open' : 'Closed'), copyWith(open: () => null)),
        if (answered != null)
          (
            tr(answered! ? 'Answered' : 'Not yet answered'),
            copyWith(answered: () => null),
          ),
        if (oldestFirst) (tr('Oldest first'), copyWith(oldestFirst: false)),
      ];

  List<T> apply<T>(
    List<T> all, {
    required bool Function(T item) isOpen,
    required bool Function(T item) matches,
    bool Function(T item)? isAnswered,
  }) {
    final out = all
        .where(
          (e) =>
              (open == null || isOpen(e) == open) &&
              (answered == null || isAnswered?.call(e) == answered) &&
              matches(e),
        )
        .toList();
    if (!oldestFirst) return out;
    return [
      ...out.where(isOpen).toList().reversed,
      ...out.where((e) => !isOpen(e)).toList().reversed,
    ];
  }
}

Future<OpenFilter?> showOpenFilter(
  BuildContext context, {
  required String title,
  required OpenFilter current,
  required int Function(OpenFilter filter) count,
  bool withAnswered = false,
}) =>
    showFilterSheet<OpenFilter>(
      context,
      title: title,
      current: current,
      cleared: const OpenFilter(),
      count: count,
      groups: (context, f, set) => [
        FilterGroup('Status', [
          FilterChoice(
            tr('All'),
            f.open == null,
            () => set(f.copyWith(open: () => null)),
          ),
          FilterChoice(
            tr('Open'),
            f.open == true,
            () => set(f.copyWith(open: () => true)),
          ),
          FilterChoice(
            tr('Closed'),
            f.open == false,
            () => set(f.copyWith(open: () => false)),
          ),
        ]),
        if (withAnswered)
          FilterGroup('Your answer', [
            FilterChoice(
              tr('All'),
              f.answered == null,
              () => set(f.copyWith(answered: () => null)),
            ),
            FilterChoice(
              tr('Answered'),
              f.answered == true,
              () => set(f.copyWith(answered: () => true)),
            ),
            FilterChoice(
              tr('Not yet answered'),
              f.answered == false,
              () => set(f.copyWith(answered: () => false)),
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
      ],
    );
