// A web view for tests: records what it was asked to load and lets the
// test report progress, success and errors as the real one would.

import 'package:flutter/widgets.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';

class FakeWebEngine extends AppWebEngine {
  FakeWebEngine(this.callbacks) {
    all.add(this);
  }

  /// Every engine made since the last [reset], oldest first.
  static final List<FakeWebEngine> all = [];

  /// The engine of the page on screen.
  static FakeWebEngine get last => all.last;

  static void reset() => all.clear();

  final AppWebEngineCallbacks callbacks;

  /// Every URL [load] was called with.
  final List<Uri> loads = [];
  bool disposed = false;

  @override
  void load(Uri url) => loads.add(url);

  @override
  Widget build(BuildContext context) =>
      const SizedBox.expand(key: ValueKey('fakeWebContent'));

  @override
  void dispose() => disposed = true;
}
