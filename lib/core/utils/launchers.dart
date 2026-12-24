// Opening links outside the app: web pages, WhatsApp, and the links the
// server or a web page gives ([openExternalLink]).

import 'package:url_launcher/url_launcher.dart';

/// Opens a URI; `launchUrl` by default. Tests pass their own.
typedef UriLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

Future<bool> _launch(Uri uri, LaunchMode mode) => launchUrl(uri, mode: mode);

/// Opens [url] outside the app (browser or the app that handles it).
///
/// Returns `false`, without throwing, when [url] is missing, isn't an
/// absolute URL, or can't be opened. The caller decides what to show.
Future<bool> openUrl(
  String? url, {
  LaunchMode mode = LaunchMode.externalApplication,
  UriLauncher launcher = _launch,
}) async {
  final uri = _parse(url);
  if (uri == null) return false;
  return _tryLaunch(uri, mode, launcher);
}

/// The schemes of links that come from the server or a web page (banners,
/// web views, install guides) and may be opened: web pages, WhatsApp, a
/// phone call and an email. Anything else (`intent:`, `sms:`, `file:`,
/// another app's scheme) is refused.
const Set<String> externalLinkSchemes = {
  'http',
  'https',
  'whatsapp',
  'tel',
  'mailto',
};

/// Whether [uri] is a link [openExternalLink] opens.
bool isExternalLink(Uri uri) => externalLinkSchemes.contains(uri.scheme);

/// As [openUrl], for a link the app didn't write itself (a banner's `url`,
/// a link in a web view or in an install guide): only
/// [externalLinkSchemes] are opened. Returns `false` for any other.
Future<bool> openExternalLink(
  String? url, {
  UriLauncher launcher = _launch,
}) async {
  final uri = _parse(url);
  if (uri == null || !isExternalLink(uri)) return false;
  return _tryLaunch(uri, LaunchMode.externalApplication, launcher);
}

/// Opens WhatsApp at [whatsappUrl] (`support.whatsapp_url` from
/// app-config, `https://wa.me/{digits}`), with [message] prefilled when it's
/// given.
///
/// Returns `false`, without throwing, when the URL is missing or invalid, or
/// WhatsApp can't be opened. Widgets hide WhatsApp entry points when the URL
/// is missing (T-0.20).
Future<bool> openWhatsApp(
  String? whatsappUrl, {
  String? message,
  UriLauncher launcher = _launch,
}) async {
  final uri = whatsappUri(whatsappUrl, message: message);
  if (uri == null) return false;
  return _tryLaunch(uri, LaunchMode.externalApplication, launcher);
}

/// [whatsappUrl] with `?text=` set to [message], or `null` when the URL is
/// missing or invalid. A blank [message] adds nothing.
///
/// Spaces are written `%20`, never `+`: WhatsApp on iOS can show a `+` as
/// it is.
Uri? whatsappUri(String? whatsappUrl, {String? message}) {
  final uri = _parse(whatsappUrl);
  if (uri == null) return null;
  final text = message?.trim();
  if (text == null || text.isEmpty) return uri;
  final query = {...uri.queryParameters, 'text': text}.entries
      .map(
        (e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
      )
      .join('&');
  return uri.replace(query: query);
}

/// [url] as an absolute URI (with a host for `http`/`https`), or `null`.
Uri? _parse(String? url) {
  final trimmed = url?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return null;
  if ((uri.isScheme('http') || uri.isScheme('https')) && uri.host.isEmpty) {
    return null;
  }
  return uri;
}

Future<bool> _tryLaunch(Uri uri, LaunchMode mode, UriLauncher launcher) async {
  try {
    return await launcher(uri, mode);
  } catch (_) {
    // PlatformException when no app handles the URI, among others.
    return false;
  }
}
