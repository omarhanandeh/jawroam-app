// Whether this app version must be updated before it can be used.

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `true` once the app knows it's too old: after any 426 `update_required`
/// (T-0.7), or when Splash finds the version below `min_app_version`
/// (T-1.3). It never goes back to `false` while the app runs.
///
/// The router sends every route to `/update-required` while it's `true`.
class UpdateRequiredNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void require() => state = true;
}

final updateRequiredProvider = NotifierProvider<UpdateRequiredNotifier, bool>(
  UpdateRequiredNotifier.new,
);
