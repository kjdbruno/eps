import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../l10n/lang.dart';
import '../../realtime/live_refresh.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import 'eps_loader.dart';
import 'eps_ui.dart';

/// The slate page colour the list pages sit on, with light cards on top.
const kListBackground = Color(0xFFF6F9FC);

/// The space at the sides of the header card and of the cards under it.
const _side = 14.0;

/// A list page as a feed, shared by feedback, discussions and surveys: a header card holding the
/// title, the search and the filter button (and the page's [action], when it has one), then one
/// card per item.
class FeedPage<T> extends StatefulWidget {
  const FeedPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.loader,
    required this.idOf,
    required this.apply,
    required this.cardBuilder,
    required this.chips,
    required this.onFilter,
    required this.emptyIcon,
    required this.emptyText,
    required this.loadingText,
    this.leading,
    this.action,
    this.onReload,
    this.live = const [],
    this.deckBuilder,
  });

  final String title;
  final String subtitle;

  /// The header card's gradient.
  final List<Color> colors;

  final Future<List<T>> Function() loader;

  /// Tells one item from another, so that a card keeps what it shows when the list is loaded again.
  final int Function(T item) idOf;

  /// [all] narrowed and ordered by the page's filter and by what is typed in the search, which
  /// comes lower-cased.
  final List<T> Function(List<T> all, String query) apply;
  final Widget Function(BuildContext context, T item) cardBuilder;

  /// What is filtering the list now, each with what removing it does.
  final List<(String, VoidCallback)> chips;

  /// Opens the page's filter.
  final void Function(List<T> all, String query) onFilter;

  final IconData emptyIcon;
  final String emptyText;
  final String loadingText;

  /// The button at the top left of the header card: the way back, on a page opened from another.
  final Widget? leading;

  /// The button at the top right of the header card.
  final Widget? action;

  /// Called each time the list is loaded again, to drop whatever was kept about the old one.
  final VoidCallback? onReload;

  /// The modules whose changes reload this list by themselves.
  final List<String> live;

  /// Shows the items as a swipe deck (like the Home page) instead of a list: given the items shown now,
  /// it returns the deck, which is given the room under the header.
  final Widget Function(BuildContext context, List<T> shown)? deckBuilder;

  @override
  State<FeedPage<T>> createState() => FeedPageState<T>();
}

class FeedPageState<T> extends State<FeedPage<T>> {
  final _search = TextEditingController();
  late Future<List<T>> _future;
  String _query = '';
  LiveRefresh? _live;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
    if (widget.live.isNotEmpty) {
      _live = LiveRefresh.listen(context, widget.live, _reloadQuietly);
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Swaps the new list in when it arrives: the search, filter and scroll position stay.
  Future<void> _reloadQuietly() async {
    final next = widget.loader();
    await next;
    if (!mounted) return;
    widget.onReload?.call();
    setState(() => _future = next);
  }

  Future<void> reload() async {
    if (!mounted) return;
    widget.onReload?.call();
    setState(() {
      _future = widget.loader();
    });
    await _future.catchError((_) => <T>[]);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<AuthController>().isAuthenticated;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // the header is a card with the page showing above it, so the status bar icons are dark
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: FutureBuilder<List<T>>(
          future: _future,
          builder: (context, snap) {
            final loading = snap.connectionState == ConnectionState.waiting &&
                !snap.hasData;
            final all = snap.data ?? <T>[];
            return Column(
              children: [
                _header(signedIn, all),
                Expanded(
                  child: EpsRefresh(
                    onRefresh: reload,
                    child: _list(
                      loading,
                      snap.error,
                      all,
                      widget.apply(all, _query),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(bool signedIn, List<T> all) {
    return SafeArea(
      bottom: false,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(_side, 8, _side, 0),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.colors,
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppTheme.deep.withValues(alpha: 0.22),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!signedIn ||
                widget.leading != null ||
                widget.action != null) ...[
              Row(
                children: [
                  if (widget.leading != null)
                    widget.leading!
                  else if (!signedIn)
                    const HomeCircle(),
                  const Spacer(),
                  if (widget.action != null) widget.action!,
                ],
              ),
              const SizedBox(height: 6),
            ],
            HeaderWords(widget.title, widget.subtitle),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _searchField()),
                const SizedBox(width: 10),
                _filterButton(all),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchField() {
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: _search,
      style: const TextStyle(color: AppTheme.ink),
      textInputAction: TextInputAction.search,
      onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        hintText: tr('Search...'),
        hintStyle: const TextStyle(color: AppTheme.mute),
        // a set height, so this row is as tall as the one on the new feedback page
        constraints: const BoxConstraints.tightFor(height: 52),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppTheme.mute,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppTheme.mute,
                ),
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
              ),
        border: edge,
        enabledBorder: edge,
        focusedBorder: edge,
      ),
    );
  }

  Widget _filterButton(List<T> all) {
    final n = widget.chips.length;
    return Semantics(
      button: true,
      label: tr('Filter'),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                FocusScope.of(context).unfocus();
                widget.onFilter(all, _query);
              },
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Icon(Icons.tune_rounded, color: AppTheme.primary),
              ),
            ),
          ),
          if (n > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFF2B705),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$n',
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// What is filtering the feed, each removable with a tap.
  Widget _activeFilters() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final chip in widget.chips)
            InputChip(
              label: Text(chip.$1),
              labelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppTheme.line),
              shape: const StadiumBorder(),
              deleteIconColor: AppTheme.primary,
              onDeleted: chip.$2,
            ),
        ],
      ),
    );
  }

  Widget _list(bool loading, Object? error, List<T> all, List<T> shown) {
    // the end of the list clears whatever is at the bottom: the navigation bar, or the phone's own
    final padding = EdgeInsets.fromLTRB(
      _side,
      14,
      _side,
      MediaQuery.paddingOf(context).bottom + 16,
    );
    final filtering = widget.chips.isNotEmpty;
    Widget message(IconData icon, String title, [Widget? extra]) => ListView(
          padding: padding,
          children: [
            if (filtering && all.isNotEmpty) _activeFilters(),
            const SizedBox(height: 60),
            Icon(icon, size: 46, color: AppTheme.mute),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (extra != null) ...[const SizedBox(height: 14), extra],
          ],
        );

    if (loading) {
      return ListView(
        padding: padding,
        children: [
          const SizedBox(height: 90),
          EpsLoader(caption: widget.loadingText),
        ],
      );
    }
    if (error != null) {
      return message(
        Icons.cloud_off_rounded,
        tr('Could not load'),
        Column(
          children: [
            Text(
              error is ApiException
                  ? error.message
                  : tr('Something went wrong.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.body),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(140, 46)),
              onPressed: reload,
              child: Text(tr('Retry')),
            ),
          ],
        ),
      );
    }
    if (all.isEmpty) return message(widget.emptyIcon, widget.emptyText);
    if (shown.isEmpty) {
      return message(Icons.filter_alt_outlined, tr('Nothing in this view'));
    }

    final deck = widget.deckBuilder;
    if (deck != null) {
      return LayoutBuilder(
        builder: (context, box) => ListView(
          // a list with one page in it, so that pulling down still reloads
          physics: const AlwaysScrollableScrollPhysics(),
          padding:
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 8),
          children: [
            if (filtering)
              Padding(
                padding: const EdgeInsets.fromLTRB(_side, 14, _side, 0),
                child: _activeFilters(),
              ),
            SizedBox(
              height: (box.maxHeight - (filtering ? 70 : 0) - 24)
                  .clamp(380.0, 520.0),
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: deck(context, shown),
              ),
            ),
          ],
        ),
      );
    }

    final head = filtering ? 1 : 0;
    return ListView.builder(
      padding: padding,
      itemCount: shown.length + head,
      itemBuilder: (context, i) {
        if (i < head) return _activeFilters();
        final item = shown[i - head];
        return Padding(
          key: ValueKey(widget.idOf(item)),
          padding: const EdgeInsets.only(bottom: 14),
          child: widget.cardBuilder(context, item),
        );
      },
    );
  }
}

/// The title and the line under it on a page's header card. The title is one line and the text
/// under it is given two, so the cards of different pages come out the same size.
class HeaderWords extends StatelessWidget {
  const HeaderWords(this.title, this.subtitle, {super.key});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(13) * 1.45;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: (line * 2).ceilToDouble(),
          child: Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
