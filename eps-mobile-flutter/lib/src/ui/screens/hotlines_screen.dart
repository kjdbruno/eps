import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/lang.dart';
import '../../models/directory_entry.dart';
import '../../services/directory_service.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/eps_loader.dart';
import '../widgets/feed_page.dart' show HeaderWords, kListBackground;
import '../widgets/sos_card.dart';

const _red = Color(0xFFC41E3A);

/// Each kind of number: its heading and its icon, in the order they are listed.
const _kinds = <String, (String, IconData)>{
  'emergency': ('Emergency', Icons.emergency_rounded),
  'disaster': ('Disaster', Icons.thunderstorm_rounded),
  'police': ('Police', Icons.local_police_rounded),
  'fire': ('Fire', Icons.local_fire_department_rounded),
  'medical': ('Medical', Icons.medical_services_rounded),
  'utilities': ('Utilities', Icons.bolt_rounded),
  'office': ('City offices', Icons.apartment_rounded),
};

/// Opens the phone's dialer with the number typed in; the person presses call. A device that
/// cannot call gets the number copied instead.
Future<void> dialNumber(BuildContext context, String number) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri(scheme: 'tel', path: DirectoryEntry.dialable(number)),
    );
  } catch (_) {
    opened = false;
  }
  if (opened || !context.mounted) return;
  await Clipboard.setData(ClipboardData(text: number));
  if (context.mounted) {
    showSnack(context, tr('Number copied: {number}', {'number': number}));
  }
}

/// The numbers to call, from the City's directory. Open to everyone, signed in or not.
class HotlinesScreen extends StatefulWidget {
  const HotlinesScreen({super.key});

  @override
  State<HotlinesScreen> createState() => _HotlinesScreenState();
}

class _HotlinesScreenState extends State<HotlinesScreen> {
  late Future<List<DirectoryEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<DirectoryService>().list();
  }

  Future<void> _reload() async {
    final next = context.read<DirectoryService>().list();
    setState(() => _future = next);
    await next.catchError((_) => <DirectoryEntry>[]);
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        context.read<AuthController>().isAuthenticated ? '/home' : '/',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // an SOS needs an account to come from, so a guest only gets the numbers
    final signedIn = context.watch<AuthController>().isAuthenticated;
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
                  child: FutureBuilder<List<DirectoryEntry>>(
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
                        if (signedIn) ...[
                          const SosCard(),
                          const SizedBox(height: 16),
                        ],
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

  Widget _header() {
    return Container(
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
          HeaderWords(
            tr('Emergency hotlines'),
            tr('Tap a number to call it.'),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(AsyncSnapshot<List<DirectoryEntry>> snap) {
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return const [
        Padding(padding: EdgeInsets.only(top: 70), child: EpsLoader()),
      ];
    }
    final entries = snap.data ?? const <DirectoryEntry>[];
    if (entries.isEmpty) {
      // nothing to show must never mean nothing to call
      return [
        const SizedBox(height: 40),
        Text(
          snap.hasError
              ? tr('The list could not be loaded.')
              : tr('No numbers listed yet.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTheme.body),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _red,
            minimumSize: const Size.fromHeight(54),
            shape: const StadiumBorder(),
          ),
          onPressed: () => dialNumber(context, '911'),
          icon: const Icon(Icons.call_rounded),
          label: Text(tr('In an emergency, call 911')),
        ),
      ];
    }
    return [
      for (final kind in _kinds.entries)
        if (entries.any((e) => e.category == kind.key)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            child: Row(
              children: [
                Icon(
                  kind.value.$2,
                  size: 18,
                  color: kind.key == 'emergency' ? _red : AppTheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  tr(kind.value.$1),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
          for (final e in entries.where((e) => e.category == kind.key))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EntryCard(e, urgent: kind.key == 'emergency'),
            ),
        ],
    ];
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry, {required this.urgent});

  final DirectoryEntry entry;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final color = urgent ? _red : AppTheme.primary;
    final about = [entry.description, entry.address]
        .where((s) => (s ?? '').isNotEmpty)
        .join('\n');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: urgent ? const Color(0xFFF3C6CE) : AppTheme.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            entry.name,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          if (about.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              about,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppTheme.mute,
              ),
            ),
          ],
          for (final number in entry.eachNumber) ...[
            const SizedBox(height: 10),
            Material(
              color: urgent ? _red : const Color(0xFFEAF1FF),
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => dialNumber(context, number),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          number,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: urgent ? Colors.white : color,
                          ),
                        ),
                      ),
                      Semantics(
                        label: tr('Call'),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: urgent ? Colors.white : color,
                          child: Icon(
                            Icons.call_rounded,
                            size: 19,
                            color: urgent ? _red : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
