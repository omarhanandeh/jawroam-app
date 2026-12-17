// The order on Order details (11.1.1a/b/c): `GET /esims/{id}` (API.md §6.5).
//
// Read when the page opens and again on pull to refresh (or when the
// language changes: destination names are localised by the server). No
// automatic retry: the error view has a button. Polling for install data
// on 11.1.1b is added by T-4.5.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../checkout/domain/order.dart';
import '../data/orders_repository.dart';

final esimDetailsProvider = FutureProvider.autoDispose.family<Order, int>((
  ref,
  orderId,
) {
  ref.watch(apiLanguageCodeProvider);
  return ref.watch(ordersRepositoryProvider).get(orderId);
}, retry: (_, _) => null);
