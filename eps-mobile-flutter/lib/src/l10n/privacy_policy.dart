/// The City's privacy policy as the app shows it before sign-in. It follows the portal's privacy page
/// (eps-www-quasar-external/public/privacy.html), plus what the SOS button does. Change [privacyVersion]
/// when the text changes in a way that matters: everyone is then asked to agree again.
library;

const privacyVersion = '2026-12-21';
const privacyUpdated = '21 December 2026';

/// `(heading, paragraphs)`; a paragraph that starts with "• " is a list item.
const privacySections = <(String?, List<String>)>[
  (
    null,
    [
      'The City Government of San Fernando, La Union ("the City") runs ePS, the eParticipation System: the citizen portal at eps.sanfernandocity.gov.ph and the ePS mobile app. This policy explains what personal information ePS collects, why, who sees it, how long it is kept, and the rights you have under the Data Privacy Act of 2012 (Republic Act No. 10173).',
    ]
  ),
  (
    'Who is responsible for your information',
    [
      "The City is the personal information controller for ePS. Questions, requests and concerns about your information go to the City's ePS team at cicto@sanfernandocity.gov.ph.",
    ]
  ),
  (
    'What we collect',
    [
      '• Account details: your first and last name, email address, contact number and password. The password is stored only in scrambled (hashed) form, so no one at the City can read it.',
      '• Feedback you file: what you write, the photos you attach, and the time it was filed.',
      "• Location: the app attaches your device's location to each feedback you file, so the office can find the place, and sends it while an SOS of yours is open. It is never read in the background.",
      "• SOS alerts: when you send an SOS, your name, contact number, location and the kind of help you picked go to the City's emergency dispatchers. Your location keeps being sent while the SOS is open and the app is on screen, until you cancel it or a dispatcher closes it.",
      "• Your participation: comments you post in discussions, your answers to surveys, and ratings you give to an office's response.",
      '• Device and technical information: a notification token so the app can alert you, and standard server logs (such as IP address and time of each request) kept to protect the service from abuse.',
      'If you file feedback without an account, we collect the contact details you enter for that report, so we can send you its reference number and one-time code.',
    ]
  ),
  (
    'Why we use it',
    [
      '• To route your feedback to the right City office, let that office act on it and reply to you, and let you follow its progress.',
      '• To send help to you when you raise an SOS.',
      '• To sign you in, verify your email, and help you reset a forgotten password.',
      '• To send you notifications and emails about your feedback, discussions and surveys you took part in.',
      '• To produce statistics and reports, without names, that help the City improve its services.',
      '• To keep ePS secure and prevent misuse.',
      'ePS uses automated tools to read the text of feedback and suggest which office should handle it and how urgent it is. City staff remain responsible for every decision and reply.',
      'We do not sell your information, show you advertising, or track you across other apps and websites.',
    ]
  ),
  (
    'Who can see it',
    [
      '• City offices and authorized staff handling your feedback see its content, photos, location and your name and contact details, unless you chose to file anonymously. Filing anonymously hides your name from the offices and staff; what happened, where, and your photos are handled as usual.',
      '• Emergency dispatchers and supervising staff see your SOS alerts. To name the place on their screen, the coordinates of an SOS, without your name, are looked up with the OpenStreetMap map service.',
      '• Other residents see the comments you post in public discussions, with your name. Survey results are shown only as totals.',
      '• Service providers that run parts of ePS for the City, only as far as needed: an email service to send verification codes and updates, Google Firebase Cloud Messaging and Apple Push Notification service to deliver notifications, and AI text-analysis services that process the text of feedback to suggest routing and replies.',
      '• Government authorities when the law requires it.',
    ]
  ),
  (
    'How long we keep it',
    [
      "Feedback, SOS alerts and the City's responses are public service records and are kept as long as the City is required to keep them. Account details are kept while your account is open.",
    ]
  ),
  (
    'Closing your account',
    [
      'You can delete your account at any time in the ePS app (Profile, then Delete my account) or by emailing cicto@sanfernandocity.gov.ph. When you do, the account can no longer sign in and your name, email address and contact number are removed from it. Feedback you already filed stays with the City as a record and so offices can finish acting on it, but it no longer shows your name.',
    ]
  ),
  (
    'How we protect it',
    [
      'ePS is reached only over encrypted connections (HTTPS). Access to personal information is limited to authorized City staff, each with their own account, and their actions are logged.',
    ]
  ),
  (
    'Your rights',
    [
      'Under the Data Privacy Act you have the right to be informed, to access your information, to object, to have it corrected, to have it erased or blocked when the law allows, to data portability, and to claim damages. To use any of these rights, email cicto@sanfernandocity.gov.ph. If you are not satisfied with our answer, you may file a complaint with the National Privacy Commission (privacy.gov.ph).',
    ]
  ),
  (
    'Children',
    [
      "ePS is meant for residents who can make reports on their own. A minor should use ePS with a parent's or guardian's help.",
    ]
  ),
  (
    'Changes to this policy',
    [
      'When we change this policy we will update the date above. Significant changes will also be announced in the app or on the portal.',
    ]
  ),
];
