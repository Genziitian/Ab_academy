import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../theme.dart';

Future<void> _open(BuildContext context, String url, String missing) async {
  final uri = Uri.tryParse(url);
  if (url.isEmpty || uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) snack(context, missing);
  }
}

Future<void> openPrivacyPolicy(BuildContext context) =>
    _open(context, Config.privacyPolicyUrl, 'The privacy policy could not be opened.');

Future<void> emailSupport(BuildContext context) => _open(
  context,
  Config.supportEmail.isEmpty ? '' : 'mailto:${Config.supportEmail}',
  'No email app found. Write to ${Config.supportEmail}.',
);
