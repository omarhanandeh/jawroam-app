// A web page inside the app (PLAN §3), from Stitch 10.4 / 10.4a (loading
// and loaded) and 10.4b (error): a white bar with a centred title and a
// close button on the end side, a 3px progress bar under it, then the page.
//
// When the page can't load (no connection, DNS, timeout) it shows the
// 10.4b error: `wifi_off`, "ما قدرنا نفتح الصفحة" and a retry button.
// Links that aren't web pages (WhatsApp, `tel:`, `mailto:`) open in their
// own app.
//
// Used by the device check (09, T-1.13) and the legal pages (10.4, T-2.12).
// The web view itself sits behind [AppWebEngine], so tests can drive it
// without a platform web view: they set [appWebEngineFactory].

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../utils/launchers.dart';
import 'app_top_bar.dart';
import 'error_view.dart';

/// [url] as an `http` / `https` URI with a host, or `null` when it's
/// missing or anything else (relative, `javascript:`, `mailto:`…): the only
/// URLs the app opens in [AppWebViewPage].
Uri? webPageUri(String? url) {
  final uri = Uri.tryParse(url?.trim() ?? '');
  if (uri == null || uri.host.isEmpty) return null;
  if (!uri.isScheme('http') && !uri.isScheme('https')) return null;
  return uri;
}

/// What the page needs from a web view. [load] may be called again (retry,
/// or a new URL after a language switch).
abstract class AppWebEngine {
  /// Starts loading [url].
  void load(Uri url);

  /// The page itself.
  Widget build(BuildContext context);

  /// Releases the web view.
  void dispose() {}
}

/// The engine's reports to the page.
class AppWebEngineCallbacks {
  const AppWebEngineCallbacks({
    required this.onProgress,
    required this.onLoaded,
    required this.onError,
    required this.onExternalLink,
  });

  /// 0 to 100.
  final ValueChanged<int> onProgress;

  /// The page finished loading.
  final VoidCallback onLoaded;

  /// The page itself (not one of its images or scripts) failed to load.
  final VoidCallback onError;

  /// A link that isn't `http` / `https`, which the web view doesn't open.
  final ValueChanged<Uri> onExternalLink;
}

/// Builds the engine for a page. Tests replace it.
AppWebEngine Function(AppWebEngineCallbacks callbacks) appWebEngineFactory =
    WebViewEngine.new;

/// [AppWebEngine] on `webview_flutter`.
class WebViewEngine extends AppWebEngine {
  WebViewEngine(AppWebEngineCallbacks callbacks)
    : _controller = WebViewController() {
    var failed = false;
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null || uri.isScheme('http') || uri.isScheme('https')) {
              return NavigationDecision.navigate;
            }
            callbacks.onExternalLink(uri);
            return NavigationDecision.prevent;
          },
          onPageStarted: (_) => failed = false,
          onProgress: callbacks.onProgress,
          onPageFinished: (_) {
            // Also called after a failed load, which already reported.
            if (!failed) callbacks.onLoaded();
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? true) {
              failed = true;
              callbacks.onError();
            }
          },
        ),
      );
  }

  final WebViewController _controller;

  @override
  void load(Uri url) => _controller.loadRequest(url);

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

/// A full-screen web page with [title], loading [url].
///
/// When [url] changes (the links follow the app language, so they change
/// after a language switch) the new one loads.
class AppWebViewPage extends StatefulWidget {
  const AppWebViewPage({
    super.key,
    required this.title,
    required this.url,
    this.onClose,
  });

  /// Already translated.
  final String title;
  final Uri url;

  /// Called by the close button. Defaults to popping the page.
  final VoidCallback? onClose;

  /// The height of the progress bar.
  static const double progressHeight = 3;

  @override
  State<AppWebViewPage> createState() => _AppWebViewPageState();
}

class _AppWebViewPageState extends State<AppWebViewPage> {
  late final AppWebEngine _engine;
  int _progress = 0;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _engine = appWebEngineFactory(
      AppWebEngineCallbacks(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0, 100));
        },
        onLoaded: () {
          if (mounted) setState(() => _loading = false);
        },
        onError: () {
          if (mounted) {
            setState(() {
              _failed = true;
              _loading = false;
            });
          }
        },
        onExternalLink: (uri) => openUrl(uri.toString()),
      ),
    );
    _engine.load(widget.url);
  }

  @override
  void didUpdateWidget(AppWebViewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load();
  }

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _failed = false;
      _loading = true;
      _progress = 0;
    });
    _engine.load(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppTopBar(
        title: widget.title,
        showBack: false,
        actions: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: widget.onClose ?? () => Navigator.maybePop(context),
            icon: Icon(Symbols.close, size: 24, color: colors.primary),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProgressBar(visible: _loading && !_failed, value: _progress / 100),
          Expanded(
            child: _failed
                ? LayoutBuilder(
                    // Centred in the page (Stitch 10.4b), and scrollable
                    // when large text makes it taller than the screen.
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Center(
                          child: ErrorView(
                            error: const ApiException(
                              errorCode: ApiErrorCode.networkError,
                            ),
                            title: t.webViewErrorTitle,
                            onRetry: _load,
                          ),
                        ),
                      ),
                    ),
                  )
                : _engine.build(context),
          ),
        ],
      ),
    );
  }
}

/// 3px: a `border` track with a cyanLight fill that grows from the start
/// side (Stitch 10.4). Before the first report it shows a small start, so
/// the page never looks stuck. It fades out once the page has loaded,
/// keeping its height so the page doesn't move.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.visible, required this.value});

  final bool visible;
  final double value;

  /// The fill before the engine reports any progress.
  static const double _minFill = 0.1;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: Semantics(
        label: visible ? t.loadingLabel : null,
        child: Container(
          key: const ValueKey('webViewProgress'),
          height: AppWebViewPage.progressHeight,
          color: colors.border,
          alignment: AlignmentDirectional.centerStart,
          child: AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 150),
            widthFactor: value.clamp(_minFill, 1.0),
            heightFactor: 1,
            child: ColoredBox(color: colors.cyanLight),
          ),
        ),
      ),
    );
  }
}
