import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../state/sos_controller.dart';
import '../../theme/app_theme.dart';
import '../screens/hotlines_screen.dart' show dialNumber;
import 'sos_kinds.dart';

const _red = Color(0xFFC41E3A);

/// The SOS sheet that slides up over the home page.
Future<void> showSosSheet(BuildContext context) async {
  final sos = context.read<SosController>();
  // the Superadmin switched SOS off: the button stays, and says so (an SOS already open can still be followed)
  if (!sos.enabled && !sos.active) {
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('SOS is currently disabled')),
        content: Text(
          tr('This part of the system is switched off for now. In an emergency call 911.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(tr('OK')),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              dialNumber(context, '911');
            },
            child: Text(tr('Call 911')),
          ),
        ],
      ),
    );
    return;
  }
  sos.clearChoice();
  sos.prepare(); // the position is looked for while they reach for the slider
  sos.refresh();
  sos.loadKinds();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const SosSheet(),
  );
}

class SosSheet extends StatelessWidget {
  const SosSheet({super.key});

  Future<void> _confirmCancel(BuildContext context) async {
    final sos = context.read<SosController>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('Cancel your SOS?')),
        content: Text(
          tr('The dispatcher is told you cancelled it, and your location stops being sent.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr('Keep it open')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr('Cancel SOS')),
          ),
        ],
      ),
    );
    if (yes == true) await sos.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final sos = context.watch<SosController>();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ...sos.active ? _open(context, sos) : _ready(context, sos),
            if (sos.error != null) ...[
              const SizedBox(height: 14),
              _Note(sos.error!, icon: Icons.error_outline_rounded, bad: true),
            ],
            const SizedBox(height: 14),
            _call(context, filled: sos.active || sos.error != null),
            if (sos.active) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: sos.busy ? null : () => _confirmCancel(context),
                child: Text(
                  tr('I am safe — cancel SOS'),
                  style: const TextStyle(
                    color: AppTheme.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Nothing is open: the slider.
  List<Widget> _ready(BuildContext context, SosController sos) {
    final last = sos.alert;
    return [
      if (last != null) ...[
        _Note(
          last.status == 'cancelled'
              ? tr('You cancelled your last SOS.')
              : tr('The dispatcher closed your last SOS.'),
          icon: Icons.check_circle_outline_rounded,
        ),
        const SizedBox(height: 14),
      ],
      _Head(
        title: tr('Send an SOS'),
        words: tr(
          'The City’s emergency dispatcher gets your name, number and live location.',
        ),
      ),
      const SizedBox(height: 16),
      _kinds(context, sos),
      const SizedBox(height: 16),
      _fixLine(sos),
      const SizedBox(height: 16),
      SlideToSend(
        label: tr('Slide to send SOS'),
        busy: sos.busy,
        onSend: () {
          HapticFeedback.heavyImpact();
          context.read<SosController>().raise();
        },
      ),
      const SizedBox(height: 10),
      Text(
        tr('Use it only in a real emergency.'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: AppTheme.mute),
      ),
    ];
  }

  /// An SOS is open.
  List<Widget> _open(BuildContext context, SosController sos) {
    final answered = sos.alert!.status == 'acknowledged';
    final sent = sos.alert!.locatedAt?.toLocal();
    return [
      _Head(
        icon: answered ? Icons.support_agent_rounded : Icons.sensors_rounded,
        color: answered ? const Color(0xFF1C8A3B) : _red,
        title: answered ? tr('A dispatcher is responding') : tr('SOS sent'),
        words: answered
            ? tr('Keep your phone near you. They may call.')
            : tr(
                'Waiting for a dispatcher to answer. If you can, call 911 too.',
              ),
      ),
      const SizedBox(height: 16),
      _kinds(context, sos),
      const SizedBox(height: 16),
      if (sos.offline)
        _Note(
          tr('No connection. Your location is not getting through.'),
          icon: Icons.wifi_off_rounded,
          bad: true,
        )
      else if (sent != null)
        _Note(
          tr(
              'Location sent at {time}. Keep the app open so it stays current.',
              {
                'time': TimeOfDay.fromDateTime(sent).format(context),
              }),
          icon: Icons.my_location_rounded,
        )
      else
        _fixLine(sos),
    ];
  }

  // never required: the slider works with nothing picked, and it can be picked afterwards
  Widget _kinds(BuildContext context, SosController sos) => SosKindPicker(
        kinds: sos.kinds,
        value: sos.category,
        onChanged: (kind) {
          HapticFeedback.selectionClick();
          context.read<SosController>().choose(kind);
        },
      );

  Widget _fixLine(SosController sos) => switch (sos.fix) {
        SosFix.looking => _Note(
            tr('Finding your location…'),
            icon: Icons.location_searching_rounded,
          ),
        SosFix.ready => _Note(
            sos.place?.accuracy == null
                ? tr('Your location is ready.')
                : tr(
                    'Your location is ready, within about {m} m.',
                    {'m': sos.place!.accuracy!.round()},
                  ),
            icon: Icons.my_location_rounded,
          ),
        SosFix.off => _Note(
            tr('Location is off. Turn it on, or tell the dispatcher where you are when they call.'),
            icon: Icons.location_disabled_rounded,
            bad: true,
          ),
        SosFix.denied => _Note(
            tr('Location is not allowed. You can still send, then tell the dispatcher where you are.'),
            icon: Icons.location_disabled_rounded,
            bad: true,
          ),
        SosFix.none => _Note(
            tr('Your location is not found yet. You can still send.'),
            icon: Icons.location_searching_rounded,
          ),
      };

  Widget _call(BuildContext context, {required bool filled}) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    final label = Text(
      tr('Call {number}', {'number': '911'}),
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    );
    const icon = Icon(Icons.call_rounded, size: 19);
    void call() => dialNumber(context, '911');
    return filled
        ? FilledButton.icon(
            onPressed: call,
            icon: icon,
            label: label,
            style: FilledButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: shape,
            ),
          )
        : OutlinedButton.icon(
            onPressed: call,
            icon: icon,
            label: label,
            style: OutlinedButton.styleFrom(
              foregroundColor: _red,
              side: const BorderSide(color: Color(0xFFF1C4CC)),
              minimumSize: const Size.fromHeight(52),
              shape: shape,
            ),
          );
  }
}

class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    required this.words,
    this.icon = Icons.emergency_rounded,
    this.color = _red,
  });

  final String title;
  final String words;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: color.withValues(alpha: 0.12),
            child: CircleAvatar(
              radius: 25,
              backgroundColor: color,
              child: Icon(icon, size: 28, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 21,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            words,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppTheme.body,
            ),
          ),
        ],
      );
}

class _Note extends StatelessWidget {
  const _Note(this.words, {required this.icon, this.bad = false});

  final String words;
  final IconData icon;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final ink = bad ? const Color(0xFFA52E22) : AppTheme.ink;
    return Semantics(
      liveRegion: bad,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bad ? const Color(0xFFFCE8E6) : AppTheme.accent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: bad ? ink : AppTheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                words,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A slider that has to be dragged to its end, so a pocket or a stray tap sends nothing. A screen reader, which cannot
/// drag, gets it as a button.
class SlideToSend extends StatefulWidget {
  const SlideToSend({
    super.key,
    required this.label,
    required this.onSend,
    this.busy = false,
  });

  final String label;
  final VoidCallback onSend;
  final bool busy;

  @override
  State<SlideToSend> createState() => _SlideToSendState();
}

class _SlideToSendState extends State<SlideToSend> {
  static const _height = 66.0;
  static const _thumb = 58.0;
  static const _gap = (_height - _thumb) / 2;

  /// How far along the thumb is, 0 to 1.
  double _at = 0;
  bool _dragging = false;

  void _end() {
    final far = _at >= 0.9;
    setState(() {
      _dragging = false;
      _at = 0;
    });
    if (far && !widget.busy) widget.onSend();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !widget.busy,
      label: widget.label,
      onTap: widget.busy ? null : widget.onSend,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final run = box.maxWidth - _thumb - _gap * 2;
          final at = widget.busy ? 1.0 : _at;
          final glide =
              _dragging ? Duration.zero : const Duration(milliseconds: 220);
          return Container(
            height: _height,
            decoration: BoxDecoration(
              color: const Color(0xFFFBE7EA),
              borderRadius: BorderRadius.circular(_height / 2),
            ),
            child: Stack(
              children: [
                // the red that follows the thumb
                AnimatedPositioned(
                  duration: glide,
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: _thumb + _gap * 2 + run * at,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _red.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(_height / 2),
                    ),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _thumb + 8),
                    child: Opacity(
                      opacity: (1 - at * 1.6).clamp(0.0, 1.0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _red,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: glide,
                  left: _gap + run * at,
                  top: _gap,
                  width: _thumb,
                  height: _thumb,
                  child: GestureDetector(
                    onHorizontalDragStart: widget.busy
                        ? null
                        : (_) => setState(() => _dragging = true),
                    onHorizontalDragUpdate: widget.busy
                        ? null
                        : (d) => setState(
                              () => _at =
                                  (_at + d.delta.dx / run).clamp(0.0, 1.0),
                            ),
                    onHorizontalDragEnd: widget.busy ? null : (_) => _end(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _red,
                        boxShadow: [
                          BoxShadow(
                            color: _red.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: widget.busy
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.keyboard_double_arrow_right_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
