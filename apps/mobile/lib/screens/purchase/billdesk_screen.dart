import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../theme/app_colors.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

/// What the `billdesk` function returns for opening BillDesk's payment page.
class BillDeskPage {
  const BillDeskPage({
    required this.orderId,
    required this.amountInr,
    required this.url,
    required this.form,
    required this.returnPrefix,
  });

  factory BillDeskPage.fromJson(Map<String, dynamic> j) => BillDeskPage(
    orderId: j['order_id'] as String,
    amountInr: (j['amount_inr'] as num).toInt(),
    url: j['payment_page'] as String,
    form: Map<String, String>.from(j['form'] as Map),
    returnPrefix: j['return_prefix'] as String,
  );

  final String orderId;
  final int amountInr;
  final String url;
  final Map<String, String> form;

  /// The app URL the server redirects to when BillDesk is done.
  final String returnPrefix;
}

/// BillDesk's payment page in a WebView. Pops with the server's verdict
/// ('paid', 'pending' or 'failed') when BillDesk hands back, or null if the
/// student leaves; the checkout then asks the server for the real status
/// either way, so nothing here is trusted on its own.
class BillDeskScreen extends StatefulWidget {
  const BillDeskScreen({super.key, required this.page});

  final BillDeskPage page;

  @override
  State<BillDeskScreen> createState() => _BillDeskScreenState();
}

class _BillDeskScreenState extends State<BillDeskScreen> {
  late final WebViewController _web;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onNavigationRequest: (req) {
            final url = req.url;
            if (url.startsWith(widget.page.returnPrefix)) {
              Navigator.of(context).pop(Uri.parse(url).queryParameters['state']);
              return NavigationDecision.prevent;
            }
            final uri = Uri.tryParse(url);
            final scheme = uri?.scheme ?? '';
            if (scheme == 'https' || scheme == 'about' || scheme == 'data') {
              return NavigationDecision.navigate;
            }
            // UPI apps (upi://, intent://, tez:// …) open outside the WebView.
            if (uri != null) _openExternal(uri);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadHtmlString(_autoPost());
  }

  Future<void> _openExternal(Uri uri) async {
    var target = uri;
    if (uri.scheme == 'intent') {
      // intent://pay?...#Intent;scheme=upi;package=...;end → upi://pay?...
      final s = uri.toString();
      final scheme = RegExp(r';scheme=([^;]+)').firstMatch(s)?.group(1);
      final rest = s.substring('intent://'.length).split('#Intent').first;
      if (scheme != null) target = Uri.parse('$scheme://$rest');
    }
    final opened = await launchUrl(target, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!opened && mounted) showDemoSnack(context, tx.paymentNotCompleted);
  }

  /// A page that posts the order to BillDesk as soon as it loads, as
  /// BillDesk's web checkout expects.
  String _autoPost() {
    const esc = HtmlEscape(HtmlEscapeMode.attribute);
    final fields = widget.page.form.entries
        .map((e) => '<input type="hidden" name="${esc.convert(e.key)}" value="${esc.convert(e.value)}">')
        .join();
    return '''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body onload="document.forms[0].submit()">
<form method="POST" action="${esc.convert(widget.page.url)}">$fields</form>
</body></html>''';
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tx.leavePaymentTitle),
        content: Text(tx.leavePaymentBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tx.stayOnPayment)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tx.leavePayment)),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _web.canGoBack()) {
          await _web.goBack();
        } else if (await _confirmLeave() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          title: Text(tx.securePayment),
          leading: IconButton(
            tooltip: tx.close,
            icon: const Icon(Icons.close),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
            },
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _web),
            if (_loading) const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}
