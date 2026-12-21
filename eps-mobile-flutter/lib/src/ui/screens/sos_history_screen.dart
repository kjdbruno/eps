import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/sos_alert.dart';
import '../../services/sos_service.dart';
import '../../state/sos_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/eps_loader.dart';
import '../widgets/feed_page.dart' show HeaderWords, kListBackground;
import '../widgets/format.dart';
import '../widgets/sos_card.dart';
import '../widgets/sos_kinds.dart';
import '../widgets/sos_sheet.dart';

/// The SOS alerts the citizen has sent, newest first.
class SosHistoryScreen extends StatefulWidget {
  const SosHistoryScreen({super.key});

  @override
  State<SosHistoryScreen> createState() => _SosHistoryScreenState();
}

class _SosHistoryScreenState extends State<SosHistoryScreen> {
  late Future<List<SosAlert>> _future;
  late final SosController _sos;
  String? _seen;

  String get _state =>
      '${_sos.alert?.id} ${_sos.alert?.status} ${_sos.alert?.category}';

  @override
  void initState() {
    super.initState();
    _sos = context.read<SosController>();
    _seen = _state;
    _sos.addListener(_changed);
    _future = context.read<SosService>().history();
  }

  @override
  void dispose() {
    _sos.removeListener(_changed);
    super.dispose();
  }

  // one was sent, answered or closed while this page is open
  void _changed() {
    if (_state == _seen) return;
    _seen = _state;
    _reload();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final next = context.read<SosService>().history();
    setState(() => _future = next);
    await next.catchError((_) => <SosAlert>[]);
  }

  void _back() =>
      context.canPop() ? context.pop() : GoRouter.of(context).go('/home');

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(),
              Expanded(
                child: EpsRefresh(
                  onRefresh: _reload,
                  child: FutureBuilder<List<SosAlert>>(
                    future: _future,
                    builder: (context, snap) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        14,
                        14,
                        14,
                        24 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      children: [
                        const SosCard(),
                        const SizedBox(height: 16),
                        ..._body(snap),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.primary, AppTheme.deep],
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              tooltip: tr('Back'),
              color: Colors.white,
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _back,
            ),
            HeaderWords(tr('My SOS'), tr('What you sent and how it ended.')),
          ],
        ),
      );

  List<Widget> _body(AsyncSnapshot<List<SosAlert>> snap) {
    Widget note(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 36),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.mute),
          ),
        );
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return const [
        Padding(padding: EdgeInsets.only(top: 40), child: EpsLoader()),
      ];
    }
    if (snap.hasError) return [note(tr('The list could not be loaded.'))];
    final alerts = snap.data ?? const <SosAlert>[];
    if (alerts.isEmpty) return [note(tr('You have not sent an SOS.'))];
    return [
      for (final a in alerts)
        Padding(
          key: ValueKey(a.id),
          padding: const EdgeInsets.only(bottom: 10),
          child: _AlertCard(a),
        ),
    ];
  }
}

const _states = <String, (String, Color, Color)>{
  'open': ('Waiting', Color(0xFFA52E22), Color(0xFFFCE8E6)),
  'acknowledged': ('Responding', Color(0xFF8A5A00), Color(0xFFFFF1D1)),
  'resolved': ('Closed', Color(0xFF1C6B35), Color(0xFFE4F6EA)),
  'cancelled': ('Cancelled', Color(0xFF4C5C79), Color(0xFFEDF1F8)),
};

class _AlertCard extends StatelessWidget {
  const _AlertCard(this.alert);

  final SosAlert alert;

  @override
  Widget build(BuildContext context) {
    final kind = alert.kind;
    final state = _states[alert.status] ?? _states['open']!;
    final answered = alert.acknowledgedAt?.toLocal();
    final ended = alert.closedAt?.toLocal();
    final round = BorderRadius.circular(22);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: round,
        side: BorderSide(
          color: alert.isActive ? const Color(0xFFF3C6CE) : AppTheme.line,
        ),
      ),
      child: InkWell(
        borderRadius: round,
        // only one that is still open has anything to do
        onTap: alert.isActive ? () => showSosSheet(context) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFFCE8E6),
                child: Icon(
                  kind == null ? Icons.sensors_rounded : sosIcon(kind),
                  size: 22,
                  color: const Color(0xFFC41E3A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${kind == null ? 'SOS' : tr(kind.label)} #${alert.id}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: state.$3,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            tr(state.$1),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: state.$2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatDate(alert.createdAt?.toLocal()),
                      style:
                          const TextStyle(fontSize: 12, color: AppTheme.body),
                    ),
                    if (answered != null)
                      _when('Answered {time}', answered, context),
                    if (ended != null)
                      _when(
                        alert.status == 'cancelled'
                            ? 'Cancelled {time}'
                            : 'Closed {time}',
                        ended,
                        context,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _when(String words, DateTime at, BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          tr(words, {'time': TimeOfDay.fromDateTime(at).format(context)}),
          style: const TextStyle(fontSize: 12, color: AppTheme.mute),
        ),
      );
}
