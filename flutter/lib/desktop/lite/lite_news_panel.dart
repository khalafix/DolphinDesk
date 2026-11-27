import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_windows/webview_windows.dart';

import 'lite_config.dart';
import 'lite_theme.dart';

/// Shows the configured company page inside the panel, like an iframe, using
/// the Edge WebView2 runtime that Windows 10/11 already ship.
class LiteNewsPanel extends StatefulWidget {
  final String lang;

  const LiteNewsPanel({Key? key, required this.lang}) : super(key: key);

  @override
  State<LiteNewsPanel> createState() => _LiteNewsPanelState();
}

enum _PageState { off, starting, unsupported, ready, failed }

class _LiteNewsPanelState extends State<LiteNewsPanel> {
  late final Uri? _url = liteNewsUrl();
  final _controller = WebviewController();
  final _subscriptions = <StreamSubscription>[];
  bool _initStarted = false;
  _PageState _state = _PageState.starting;
  bool _loading = false;
  bool _canGoBack = false;

  String t(String key) => liteText(widget.lang, key);

  @override
  void initState() {
    super.initState();
    if (_url == null) {
      _state = _PageState.off;
    } else {
      _start(_url!);
    }
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    // The controller's dispose awaits initialization, which may have failed.
    if (_initStarted) _controller.dispose().catchError((_) {});
    super.dispose();
  }

  void _setState(_PageState state) {
    if (mounted) setState(() => _state = state);
  }

  Future<void> _start(Uri url) async {
    try {
      if (await WebviewController.getWebViewVersion() == null) {
        _setState(_PageState.unsupported);
        return;
      }
      if (!mounted) return;
      _initStarted = true;
      await _controller.initialize();
      if (!mounted) return;
      _subscriptions.addAll([
        _controller.loadingState.listen((s) {
          if (mounted) setState(() => _loading = s == LoadingState.loading);
        }),
        _controller.historyChanged.listen((h) {
          if (mounted) setState(() => _canGoBack = h.canGoBack);
        }),
        _controller.onLoadError.listen((e) {
          // Superseded navigations (redirects, a second click) report this.
          if (e == WebErrorStatus.WebErrorStatusOperationCanceled) return;
          debugPrint('company page: failed to load: $e');
          _setState(_PageState.failed);
        }),
      ]);
      await _controller.setBackgroundColor(Colors.transparent);
      await _controller
          .setPopupWindowPolicy(WebviewPopupWindowPolicy.sameWindow);
      await _controller.loadUrl(url.toString());
      _setState(_PageState.ready);
    } catch (e) {
      debugPrint('company page: WebView2 unavailable: $e');
      _setState(_PageState.unsupported);
    }
  }

  Future<void> _home() async {
    final url = _url;
    if (url == null || !_controller.value.isInitialized) return;
    _setState(_PageState.ready);
    await _controller.loadUrl(url.toString());
  }

  void _openInBrowser() {
    final url = _url;
    if (url != null) launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = LitePalette.of(context);
    final webReady =
        _state == _PageState.ready || _state == _PageState.failed;
    return Container(
      decoration: BoxDecoration(
        color: p.panel,
        border: BorderDirectional(start: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 8),
            child: Row(
              children: [
                Icon(Icons.campaign_rounded, size: 20, color: p.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(t('news'),
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.text)),
                ),
                if (webReady && _canGoBack)
                  _headerButton(p, Icons.arrow_back_rounded, t('back'),
                      () => _controller.goBack()),
                if (webReady)
                  _headerButton(p, Icons.refresh_rounded, t('refresh'), _home),
                if (_url != null)
                  _headerButton(p, Icons.open_in_new_rounded,
                      t('open_in_browser'), _openInBrowser),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          Expanded(child: _buildBody(p)),
        ],
      ),
    );
  }

  Widget _headerButton(
      LitePalette p, IconData icon, String tooltip, VoidCallback onPressed) {
    return IconButton(
      tooltip: tooltip,
      splashRadius: 18,
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: p.muted),
    );
  }

  Widget _buildBody(LitePalette p) {
    switch (_state) {
      case _PageState.off:
        return _message(p, Icons.public_rounded, t('news_off'));
      case _PageState.starting:
        return const Center(
            child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2)));
      case _PageState.unsupported:
        return _message(p, Icons.web_rounded, t('webview_missing'),
            hint: t('webview_missing_hint'),
            action: (t('open_in_browser'), _openInBrowser));
      case _PageState.ready:
      case _PageState.failed:
        return Stack(
          fit: StackFit.expand,
          children: [
            Webview(
              _controller,
              permissionRequested: (url, kind, isUserInitiated) async =>
                  WebviewPermissionDecision.deny,
            ),
            if (_loading)
              const Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (_state == _PageState.failed)
              ColoredBox(
                color: p.panel,
                child: _message(
                    p, Icons.cloud_off_rounded, t('news_unavailable'),
                    hint: t('news_unavailable_hint'),
                    action: (t('retry'), _home)),
              ),
          ],
        );
    }
  }

  Widget _message(LitePalette p, IconData icon, String title,
      {String? hint, (String, VoidCallback)? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: p.muted.withOpacity(0.6)),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: p.text)),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: p.muted)),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: action.$2,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.primary,
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(action.$1),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
