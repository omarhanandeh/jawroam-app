// Keeping an auto-disposed controller alive while its request is in flight.

import 'package:flutter_riverpod/flutter_riverpod.dart';

extension KeepAliveDuring on Ref {
  /// Runs [body] with this provider kept alive, so leaving the screen in
  /// the middle of a request doesn't dispose its controller: the answer is
  /// still applied (the session is signed in, the code is remembered), and
  /// `ref` stays usable after the `await`. Without it, an auto-disposed
  /// controller whose page was popped throws on its next `ref.read`, after
  /// the server has already done the work.
  ///
  /// The provider is disposed as usual once [body] ends, if nothing
  /// listens to it any more.
  Future<T> keepAliveDuring<T>(Future<T> Function() body) async {
    final link = keepAlive();
    try {
      return await body();
    } finally {
      link.close();
    }
  }
}
