import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/complaint_service.dart';
import '../../state/auth_controller.dart';
import '../../state/features_controller.dart';
import '../widgets/app_snack.dart';
import '../../theme/app_theme.dart';
import '../widgets/eps_ui.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/duo_icon.dart';
import '../widgets/feed_page.dart';
import '../widgets/photo_picker.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/eps_loader.dart';
import '../../l10n/lang.dart';

/// Handles both flows, deciding by auth state (same split as the web
/// `ComplaintForm` `mode` prop):
///  - signed in  → `POST /complaint/account`, no OTP
///  - guest      → no form: asked to sign in or sign up (the API no longer takes guest filings)
class FileComplaintScreen extends StatefulWidget {
  const FileComplaintScreen({
    super.key,
    this.scrollController,
    this.page = false,
  });

  /// The middle tab of the navigation bar: the same form as a page, which empties itself after
  /// filing and goes on to the Feedback tab.
  final bool page;

  /// Set when the form is shown in a slide-up sheet.
  final ScrollController? scrollController;

  @override
  State<FileComplaintScreen> createState() => _FileComplaintScreenState();
}

class _FileComplaintScreenState extends State<FileComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  final _what = GlobalKey();
  final _content = TextEditingController();

  bool _anonymous = false;
  bool _loading = false;
  List<XFile> _photos = const [];

  // Mandatory location — grabbed as soon as this screen loads, no button to tap first (mirrors
  // the web ComplaintForm.vue). The backend requires both on every citizen-filed complaint (guest
  // OTP and signed-in account alike); a denied/unavailable permission blocks submit until retried.
  double? _latitude;
  double? _longitude;
  bool _locationLoading = true;
  String? _locationError;

  /// When the location was taken: a page left open must not send where the phone was before.
  DateTime? _locatedAt;

  /// Goes up after filing from the page, so the photo picker starts empty.
  int _round = 0;

  @override
  void initState() {
    super.initState();
    _captureLocation();
  }

  @override
  void dispose() {
    for (final c in [_content]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _error;

  bool get _isGuest => !context.read<AuthController>().isAuthenticated;

  Future<void> _captureLocation() async {
    setState(() {
      _locationLoading = true;
      _locationError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception(tr('Location services are turned off.'));
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(tr('Location permission denied.'));
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locatedAt = DateTime.now();
        _locationLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _latitude = null;
        _longitude = null;
        _locationLoading = false;
        _locationError = tr(
            'Location access is required to file feedback. Please allow it and try again.');
      });
    }
  }

  static const _scrolls = Duration(milliseconds: 250);

  Future<void> _submit() async {
    if (_isGuest) return; // filing needs a verified account
    if (!_formKey.currentState!.validate()) {
      // the button may be pinned far from the box it is about
      final box = _what.currentContext;
      if (box != null) {
        Scrollable.ensureVisible(box, duration: _scrolls, alignment: 0.1);
      }
      return;
    }
    final taken = _locatedAt;
    if (taken != null &&
        DateTime.now().difference(taken) > const Duration(minutes: 2)) {
      setState(() => _loading = true);
      await _captureLocation();
      if (!mounted) return;
      setState(() => _loading = false);
    }
    if (_latitude == null || _longitude == null) {
      setState(() {
        _locationError ??= tr(
            'Location access is required to file feedback. Please allow it and try again.');
        // in the sheet a toast would sit behind it, so it goes above the button
        if (widget.scrollController != null) _error = _locationError;
      });
      if (widget.scrollController == null) {
        showSnack(context, _locationError!, error: true);
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final service = context.read<ComplaintService>();
    try {
      final filed = await service.fileAccountComplaint(
        isAnonymous: _anonymous,
        content: _content.text.trim(),
        latitude: _latitude!,
        longitude: _longitude!,
        photos: _photos,
      );
      if (!mounted) return;
      final message = filed.referenceNo.isEmpty
          ? tr('Feedback submitted.')
          : filed.status == 'ongoing'
              ? tr('Feedback {ref} was sent to the right office.',
                  {'ref': filed.referenceNo})
              : tr('Feedback {ref} submitted. It will be routed shortly.',
                  {'ref': filed.referenceNo});
      if (widget.page) {
        showSnack(context, message);
        _empty();
        feedbackFiled.value++;
        context.go('/home/complaints');
      } else if (widget.scrollController != null) {
        Navigator.of(context).pop(_Filed(message));
      } else {
        showSnack(context, message);
        context.pop();
      }
    } on ApiException catch (e) {
      // shown in the form itself: a toast would sit behind the sheet
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = tr(
              'Could not submit your feedback. Check your connection and try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Ready for the next one.
  void _empty() {
    FocusManager.instance.primaryFocus?.unfocus();
    _formKey.currentState?.reset();
    _content.clear();
    setState(() {
      _anonymous = false;
      _photos = const [];
      _round++;
    });
  }

  /// "File anonymously" — only for a signed-in citizen: it hides who filed it from the offices and
  /// the staff, and nothing else.
  Widget _anonymousTile() {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _anonymous = !_anonymous),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _anonymous
              ? AppTheme.primary.withValues(alpha: 0.06)
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _anonymous ? AppTheme.primary : AppTheme.field,
          ),
        ),
        child: Row(
          children: [
            const _DuoBadge(DuoGlyph.anonymous, filled: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('File anonymously'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr('Hides only you: your name is not shown to the offices or the staff. What happened, where, and your photos are handled as usual.'),
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppTheme.body,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: _anonymous,
              onChanged: (v) => setState(() => _anonymous = v),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filing needs an account: a guest is asked to sign in or sign up instead of getting the form.
    if (_isGuest) {
      return DetailScaffold(
        colors: DetailColors.feedback,
        scrollController: widget.scrollController,
        icon: Icons.description_rounded,
        tag: tr('Account required'),
        children: [
          Text(
            tr('File feedback'),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 14),
          SignInPrompt(
            message: tr('Sign in with a verified account to file feedback.'),
          ),
        ],
      );
    }
    return widget.scrollController == null ? _page() : _sheet();
  }

  /// Feedback is switched off (Preference > Features): the form stays, with every field and button disabled.
  bool get _locked => !context.watch<FeaturesController>().on('feedback');

  Widget _lock(Widget child) => _locked
      ? IgnorePointer(child: Opacity(opacity: 0.55, child: child))
      : child;

  Widget _form() {
    return _lock(
      Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _anonymousTile(),
            const SizedBox(height: 18),
            // ---- what happened ----
            _Section(
              key: _what,
              glyph: DuoGlyph.write,
              title: tr('What happened'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _content,
                    enabled: !_locked,
                    validator: _req,
                    minLines: 5,
                    maxLines: 9,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: tr('Summary of your feedback'),
                      hintText:
                          tr('Tell us what is wrong, where, and since when...'),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftNote(
                    tr('No category to pick — we read what you write and send it to the right department automatically.'),
                    leading:
                        const DuoIcon(DuoGlyph.info, size: 20, filled: true),
                  ),
                ],
              ),
            ),

            // ---- evidence ----
            _Section(
              glyph: DuoGlyph.camera,
              title: tr('Evidence'),
              hint: 'optional',
              child: PhotoPicker(
                key: ValueKey(_round),
                onChanged: (p) => _photos = p,
                addIcon: const DuoIcon(DuoGlyph.camera, size: 30, filled: true),
              ),
            ),

            if (widget.scrollController == null) ...[
              const SizedBox(height: 6),
              ..._send(),
            ],
          ],
        ),
      ),
    );
  }

  /// Where you are, in the page's header: what the search and filter are on the other pages.
  Widget _placeRow() {
    final bad = _locationError != null;
    final loading = _locationLoading;
    final ink = bad
        ? const Color(0xFFC0392B)
        : loading
            ? AppTheme.primary
            : const Color(0xFF1C7A3D);
    final title = loading
        ? tr('Getting your location…')
        : bad
            ? tr('Location access is required')
            : tr('Location captured');
    final text = loading
        ? tr('Please allow location access when asked.')
        : bad
            ? tr('Tap the button to try again.')
            : tr('So the office can find the place.');
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: loading
                      ? const Center(
                          child: DotsSpinner(color: AppTheme.primary, size: 5),
                        )
                      : DuoIcon(
                          DuoGlyph.place,
                          size: 28,
                          filled: true,
                          color: ink,
                          fill: ink.withValues(alpha: 0.22),
                        ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (words, style) in [
                        (
                          title,
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        (
                          text,
                          const TextStyle(fontSize: 11, color: AppTheme.mute),
                        ),
                      ])
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(words, maxLines: 1, style: style),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: tr('Try again'),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: loading || _locked ? null : _captureLocation,
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Center(
                  child: DuoIcon(DuoGlyph.locate, size: 26, filled: true),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// What went wrong, if anything, and the button that files it.
  List<Widget> _send() => [
        if (_error != null) ...[
          ErrorBox(_error!),
          const SizedBox(height: 10),
        ],
        FilledButton(
          onPressed: _loading || _locked ? null : _submit,
          child: _loading
              ? const DotsSpinner(color: Colors.white)
              : Text(tr('Submit feedback')),
        ),
      ];

  /// The header card, the same size as the ones on the other pages, with where you are in it.
  Widget _header({required Widget corner}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: DetailColors.feedback,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 46, child: corner),
          const SizedBox(height: 6),
          HeaderWords(
            tr('File feedback'),
            tr('It goes straight to processing and is routed to the right office.'),
          ),
          const SizedBox(height: 16),
          _placeRow(),
        ],
      ),
    );
  }

  /// A round white button in a corner of the header.
  Widget _closer(IconData icon, String name) => Tooltip(
        message: name,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: SizedBox(
              width: 46,
              height: 46,
              child: Icon(icon, size: 22, color: AppTheme.primary),
            ),
          ),
        ),
      );

  /// As a page: the middle tab of the navigation bar, or on its own with a way back.
  Widget _page() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: SafeArea(
          bottom: false,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              14,
              8,
              14,
              MediaQuery.paddingOf(context).bottom + 16,
            ),
            children: [
              _header(
                corner: Row(
                  children: [
                    if (!widget.page)
                      _closer(Icons.arrow_back_rounded, tr('Close')),
                    const Spacer(),
                    const _DuoBadge(
                      DuoGlyph.newFeedback,
                      size: 46,
                      filled: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _form(),
            ],
          ),
        ),
      ),
    );
  }

  /// As the slide-up sheet: the same header and cards, with the button pinned under them.
  Widget _sheet() {
    return Container(
      decoration: const BoxDecoration(
        color: kListBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SheetFrame(
        bottomBar: DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE6ECF5))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _send(),
              ),
            ),
          ),
        ),
        // not a lazy list: the form must stay whole for the pinned button to check it
        child: SingleChildScrollView(
          controller: widget.scrollController,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC6D0E3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              _header(
                corner: Row(
                  children: [
                    const _DuoBadge(
                      DuoGlyph.newFeedback,
                      size: 46,
                      filled: true,
                    ),
                    const Spacer(),
                    _closer(Icons.close_rounded, tr('Close')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _form(),
            ],
          ),
        ),
      ),
    );
  }

  String? _req(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('Required.') : null;
}

/// A white card of the form: its icon, a title, an optional hint.
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.glyph,
    required this.title,
    required this.child,
    this.hint,
  });

  final DuoGlyph glyph;
  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _DuoBadge(glyph, size: 36, filled: true),
              const SizedBox(width: 10),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: Color(0xFF4C5C79),
                ),
              ),
              if (hint != null) ...[
                const SizedBox(width: 8),
                Text(
                  hint!,
                  style: const TextStyle(fontSize: 12, color: AppTheme.mute),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// A two-tone icon on a soft round tile.
class _DuoBadge extends StatelessWidget {
  const _DuoBadge(this.glyph, {this.size = 42, this.filled = false});

  final DuoGlyph glyph;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFF0F4FD),
        shape: BoxShape.circle,
      ),
      child: DuoIcon(glyph, size: size * 0.62, filled: filled),
    );
  }
}

/// What the file form hands back when it closes after a successful filing.
class _Filed {
  const _Filed(this.message);

  final String message;
}

/// Goes up with every feedback filed while the app is open, wherever it was filed from; the lists
/// showing feedback load again when it does.
final feedbackFiled = ValueNotifier<int>(0);

/// Opens the "file feedback" form as a slide-up sheet. When it was filed the sheet closes by
/// itself, the confirmation shows on the page underneath, and this returns true — so the caller
/// can refresh its list.
Future<bool> showFileFeedbackSheet(BuildContext context) async {
  // kept now: the sheet's own context is gone by the time the message is shown
  final messenger = ScaffoldMessenger.of(context);
  final filed = await showEpsSheet<_Filed>(
    context,
    (controller) => FileComplaintScreen(scrollController: controller),
  );
  if (filed == null) return false;
  snackOn(messenger, filed.message);
  feedbackFiled.value++;
  return true;
}
