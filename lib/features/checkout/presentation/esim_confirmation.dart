// "جهازي بيدعم eSIM" at checkout (04, 04a): the customer confirms their
// phone takes an eSIM before "ادفع الآن" can be tapped.
//
// The box starts ticked only when this phone's check says `supported`
// (compatStateProvider). Unknown, `varies` and unsupported phones start
// unticked; unsupported still shows the 04a warning above it, and stays
// a warning: ticking the box pays as usual (PLAN §0 #10). Once the customer
// taps the box, their answer wins over a check that finishes later.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device_check/domain/compat_state.dart';
import 'checkout_controller.dart';

/// The customer's own answer on one checkout; `null` until they tap the box.
class EsimConfirmation extends Notifier<bool?> {
  EsimConfirmation(this.request);

  final CheckoutRequest request;

  @override
  bool? build() => null;

  void set(bool value) => state = value;
}

final esimConfirmationProvider = NotifierProvider.autoDispose
    .family<EsimConfirmation, bool?, CheckoutRequest>(EsimConfirmation.new);

/// Whether the box is ticked: the customer's [answer], otherwise ticked only
/// when the phone is known to support eSIM.
bool esimConfirmed(bool? answer, CompatState compat) =>
    answer ?? compat.status == CompatStatus.supported;

/// Whether the box is ticked on the checkout of [CheckoutRequest].
final esimConfirmedProvider = Provider.autoDispose
    .family<bool, CheckoutRequest>(
      (ref, request) => esimConfirmed(
        ref.watch(esimConfirmationProvider(request)),
        ref.watch(compatStateProvider),
      ),
    );
