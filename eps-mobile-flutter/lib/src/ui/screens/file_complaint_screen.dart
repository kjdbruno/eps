import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/complaint_service.dart';
import '../../state/auth_controller.dart';
import '../widgets/app_snack.dart';
import '../../theme/app_theme.dart';
import '../widgets/eps_ui.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/photo_picker.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/eps_loader.dart';
import '../../l10n/lang.dart';

/// Handles both flows, deciding by auth state (same split as the web
/// `ComplaintForm` `mode` prop):
///  - signed in  → `POST /complaint/account`, no OTP
///  - guest      → no form: asked to sign in or sign up (the API no longer takes guest filings)
class FileComplaintScreen extends StatefulWidget {
  const FileComplaintScreen({super.key, this.scrollController});

  /// Set when the form is shown in a slide-up sheet.
  final ScrollController? scrollController;

  @override
  State<FileComplaintScreen> createState() => _FileComplaintScreenState();
}

class _FileComplaintScreenState extends State<FileComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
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

  Future<void> _submit() async {
    if (_isGuest) return; // filing needs a verified account
    if (!_formKey.currentState!.validate()) return;
    if (_latitude == null || _longitude == null) {
      setState(() {
        _locationError ??= tr(
            'Location access is required to file feedback. Please allow it and try again.');
      });
      showSnack(context, _locationError!, error: true);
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
      if (widget.scrollController != null) {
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
              : AppTheme.accent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _anonymous ? AppTheme.primary : AppTheme.field,
          ),
        ),
        child: Row(
          children: [
            const IconBox(
              Icons.visibility_off_outlined,
              size: 42,
            ),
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
    return DetailScaffold(
      colors: DetailColors.feedback,
      scrollController: widget.scrollController,
      icon: Icons.description_rounded,
      tag: tr('Signed in'),
      children: [
        Text(
          tr('File feedback'),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr('It goes straight to processing and is routed to the right office.'),
          style: const TextStyle(color: AppTheme.body, height: 1.5),
        ),
        const SizedBox(height: 18),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _anonymousTile(),
              const SizedBox(height: 18),
              // ---- what happened ----
              _Section(
                number: 1,
                title: tr('What happened'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _content,
                      validator: _req,
                      minLines: 5,
                      maxLines: 9,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: tr('Summary of your feedback'),
                        hintText: tr(
                            'Tell us what is wrong, where, and since when...'),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SoftNote(
                      tr('No category to pick — we read what you write and send it to the right department automatically.'),
                      icon: Icons.signpost_outlined,
                    ),
                  ],
                ),
              ),

              // ---- where ----
              _Section(
                number: 2,
                title: tr('Where'),
                child: _LocationCard(
                  loading: _locationLoading,
                  error: _locationError,
                  onRetry: _captureLocation,
                ),
              ),

              // ---- evidence ----
              _Section(
                number: 3,
                title: tr('Evidence'),
                hint: 'optional',
                child: PhotoPicker(onChanged: (p) => _photos = p),
              ),

              const SizedBox(height: 6),
              if (_error != null) ...[
                ErrorBox(_error!),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: _loading ? null : _submit,
                icon: _loading
                    ? const DotsSpinner(color: Colors.white)
                    : const Icon(Icons.send_rounded, size: 18),
                label:
                    Text(_loading ? tr('Sending...') : tr('Submit feedback')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String? _req(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('Required.') : null;
}

/// A numbered card of the form (`cf-sec`): a numbered dot, a title, an optional hint.
class _Section extends StatelessWidget {
  const _Section({
    required this.number,
    required this.title,
    required this.child,
    this.hint,
  });

  final int number;
  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.accent,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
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

/// The location as a status card: neutral while loading, green once captured, red when
/// the permission is refused (with a "Try again").
class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final bad = error != null;
    final ok = !loading && !bad;
    final bg = bad
        ? const Color(0xFFFCE8E6)
        : ok
            ? const Color(0xFFE4F6EA)
            : AppTheme.accent;
    final edge = bad
        ? const Color(0xFFF3C4BE)
        : ok
            ? const Color(0xFFBFE6CC)
            : AppTheme.field;
    final ink = bad
        ? const Color(0xFFA52E22)
        : ok
            ? const Color(0xFF1C6B35)
            : AppTheme.body;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: edge),
      ),
      child: Row(
        children: [
          if (loading)
            const DotsSpinner(color: AppTheme.primary)
          else
            Icon(
              bad ? Icons.error_outline_rounded : Icons.location_on_rounded,
              color: ink,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loading
                      ? tr('Getting your location…')
                      : bad
                          ? tr('Location access is required')
                          : tr('Location captured'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: ink),
                ),
                Text(
                  bad
                      ? error!
                      : loading
                          ? tr('Please allow location access when asked.')
                          : tr(
                              'It is attached to your feedback so the office can find the place.'),
                  style: TextStyle(fontSize: 12, height: 1.4, color: ink),
                ),
              ],
            ),
          ),
          if (bad) TextButton(onPressed: onRetry, child: Text(tr('Try again'))),
        ],
      ),
    );
  }
}

/// What the file form hands back when it closes after a successful filing.
class _Filed {
  const _Filed(this.message);

  final String message;
}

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
  return true;
}
