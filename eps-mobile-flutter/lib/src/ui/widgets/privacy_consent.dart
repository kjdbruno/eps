import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/lang.dart';
import '../../l10n/privacy_policy.dart';
import '../../theme/app_theme.dart';

/// Whether the person using this phone has agreed to the privacy policy. Asked before creating an
/// account (not for signing in), and remembered until the policy changes.
class PrivacyConsent {
  const PrivacyConsent._();

  static const _key = 'privacy_agreed';
  static final agreed = ValueNotifier<bool>(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    agreed.value = prefs.getString(_key) == privacyVersion;
  }

  static Future<void> set(bool yes) async {
    agreed.value = yes;
    final prefs = await SharedPreferences.getInstance();
    yes
        ? await prefs.setString(_key, privacyVersion)
        : await prefs.remove(_key);
  }

  /// True when they have agreed, or agree now in the policy window.
  static Future<bool> ensure(BuildContext context) async {
    await load();
    if (agreed.value) return true;
    if (!context.mounted) return false;
    return showPrivacyPolicy(context);
  }
}

/// The policy in a window that slides up, with "I agree" at the bottom. True when agreed.
Future<bool> showPrivacyPolicy(BuildContext context) async {
  final yes = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // over the sign-in sheet as well
    useRootNavigator: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => const FractionallySizedBox(
      heightFactor: 0.92,
      child: _PolicySheet(),
    ),
  );
  if (yes == true) await PrivacyConsent.set(true);
  return yes == true;
}

class _PolicySheet extends StatelessWidget {
  const _PolicySheet();

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Privacy Policy'),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('Updated {date}', {'date': privacyUpdated}),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.mute,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Close'),
                  color: AppTheme.ink,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.line),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
              children: [
                for (final (heading, paragraphs) in privacySections) ...[
                  if (heading != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Text(
                        heading,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  for (final words in paragraphs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        words,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.55,
                          color: AppTheme.body,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.line)),
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(tr('I agree')),
            ),
          ),
        ],
      );
}

/// The line above the button that creates an account: a tick and a link to the policy.
class PrivacyConsentRow extends StatefulWidget {
  const PrivacyConsentRow({super.key});

  @override
  State<PrivacyConsentRow> createState() => _PrivacyConsentRowState();
}

class _PrivacyConsentRowState extends State<PrivacyConsentRow> {
  @override
  void initState() {
    super.initState();
    PrivacyConsent.load();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: PrivacyConsent.agreed,
        builder: (context, agreed, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ticking it opens the policy; unticking takes the agreement back
            IconButton(
              tooltip: tr('I agree'),
              isSelected: agreed,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                agreed ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 22,
                color: agreed ? AppTheme.primary : AppTheme.mute,
              ),
              onPressed: () => agreed
                  ? PrivacyConsent.set(false)
                  : showPrivacyPolicy(context),
            ),
            Flexible(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showPrivacyPolicy(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text.rich(
                    TextSpan(
                      text: '${tr('I agree to the')} ',
                      children: [
                        TextSpan(
                          text: tr('Privacy Policy'),
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 13, color: AppTheme.body),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
