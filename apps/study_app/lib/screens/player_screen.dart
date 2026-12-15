import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../data/api.dart';
import '../theme.dart';

/// Plays a lesson in YouTube's standard embedded player, with YouTube's own
/// controls and branding untouched (as YouTube's terms require). Links out
/// of the player (the YouTube logo, "Watch on YouTube") open in the YouTube
/// app or browser instead of inside this app.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.lessonId, required this.title});

  final String lessonId;
  final String title;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  WebViewController? _web;
  String? _message;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final id = await Api.lessonVideo(widget.lessonId);
      if (!mounted) return;
      if (id == null || !RegExp(r'^[A-Za-z0-9_-]{6,20}$').hasMatch(id)) {
        setState(() => _message = 'This lesson has no video yet.');
        return;
      }
      final web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (req) {
              final uri = Uri.tryParse(req.url);
              final embed =
                  uri != null &&
                  (uri.host == 'www.youtube-nocookie.com' || uri.host == 'www.youtube.com') &&
                  uri.path.startsWith('/embed/');
              if (req.url.startsWith(Config.webOrigin) || embed || req.url == 'about:blank') {
                return NavigationDecision.navigate;
              }
              if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            },
          ),
        )
        ..loadHtmlString(_page(id), baseUrl: Config.webOrigin);
      setState(() => _web = web);
    } on NoAccess {
      if (mounted) setState(() => _message = 'Buy the course to watch this lesson.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load the video. Check your connection.');
    }
  }

  String _page(String id) {
    final origin = Uri.encodeComponent(Config.webOrigin);
    return '''<!doctype html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style>
</head><body>
<iframe src="https://www.youtube-nocookie.com/embed/$id?playsinline=1&rel=0&fs=0&origin=$origin"
 allow="autoplay; encrypted-media; picture-in-picture" referrerpolicy="strict-origin-when-cross-origin"></iframe>
</body></html>''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(
              color: Colors.black,
              child: _web != null
                  ? WebViewWidget(controller: _web!)
                  : Center(
                      child: _message == null
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _message!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              widget.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink),
            ),
          ),
        ],
      ),
    );
  }
}
