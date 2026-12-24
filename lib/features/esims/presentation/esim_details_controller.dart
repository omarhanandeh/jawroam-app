// The order on Order details (11.1.1a/b/c): `GET /esims/{id}` (API.md §6.5).
//
// Read when the page opens and again on pull to refresh (or when the
// language changes: destination names are localised by the server). No
// automatic retry: the error view has a button. Polling for install data
// on 11.1.1b is added by T-4.5. Each read tells the orders list, which reads
// itself again when its card shows another status.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../checkout/domain/order.dart';
import '../data/orders_repository.dart';
import 'esims_controller.dart';

final esimDetailsProvider = FutureProvider.autoDispose.family<Order, int>((
  ref,
  orderId,
) async {
  ref.watch(apiLanguageCodeProvider);
  final order = await ref.watch(ordersRepositoryProvider).get(orderId);
  // The list's card may show an older status.
  if (ref.mounted && ref.read(esimsControllerProvider.exists)) {
    ref.read(esimsControllerProvider.notifier).seen(order);
  }
  return order;
}, retry: (_, _) => null);
