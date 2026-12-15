import 'package:flutter/material.dart';

import '../config.dart';
import '../data/api.dart';
import '../data/auth.dart';
import '../data/billing.dart';
import '../theme.dart';
import '../widgets/links.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = db.auth.currentUser;
    final name = (user?.userMetadata?['full_name'] ?? user?.userMetadata?['name']) as String?;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Panel(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: C.accentSoft,
                  foregroundColor: C.accent,
                  child: Text(
                    ((name ?? user?.email ?? '?').trim().isEmpty ? '?' : (name ?? user?.email ?? '?'))[0]
                        .toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name != null) Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(user?.email ?? '', style: const TextStyle(color: C.ink2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore purchases'),
                  subtitle: const Text('Unlock courses bought with this Google account'),
                  onTap: () async {
                    await Billing.instance.restore();
                    if (context.mounted) snack(context, 'Checking your Google Play purchases…');
                  },
                ),
                const Divider(height: 1, color: C.rule),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  onTap: () => openPrivacyPolicy(context),
                ),
                if (Config.supportEmail.isNotEmpty) ...[
                  const Divider(height: 1, color: C.rule),
                  ListTile(
                    leading: const Icon(Icons.mail_outline),
                    title: const Text('Contact support'),
                    subtitle: Text(Config.supportEmail),
                    onTap: () => emailSupport(context),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign out'),
                  onTap: () async {
                    await Auth.signOut();
                    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                  },
                ),
                const Divider(height: 1, color: C.rule),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: C.error),
                  title: const Text('Delete account', style: TextStyle(color: C.error)),
                  onTap: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const DeleteAccountScreen())),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Account deletion inside the app, as Google Play requires for any app
/// that lets people create an account.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'Your account and access to purchased courses will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: C.error)),
          ),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _busy = true);
    try {
      await Api.requestAccountDeletion(_reason.text.trim().isEmpty ? null : _reason.text.trim());
      await Auth.signOut();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Request received'),
          content: const Text(
            'Your account and data will be deleted within 3 days. You have been signed out.',
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        snack(context, 'Could not send the request. Check your connection and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const Text('What gets deleted', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text(
            '• Your account and sign-in\n'
            '• Your name, email and profile\n'
            '• Your access to purchased courses',
            style: TextStyle(color: C.ink2, height: 1.6),
          ),
          const SizedBox(height: 16),
          const Text('What we keep', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text(
            'Purchase records (amount, date, course), without your name or email, because tax law requires us to keep them. '
            'Google Play keeps its own record of your payments; deleting your account does not refund a purchase.',
            style: TextStyle(color: C.ink2, height: 1.5),
          ),
          const SizedBox(height: 16),
          const Text('We complete deletion within 3 days.', style: TextStyle(color: C.ink2)),
          if (Config.deleteAccountUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'You can also ask for deletion without the app at ${Config.deleteAccountUrl}',
              style: const TextStyle(color: C.ink3, fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _reason,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.error),
            onPressed: _busy ? null : _delete,
            child: Text(_busy ? 'Sending…' : 'Delete my account'),
          ),
        ],
      ),
    );
  }
}
