// T-R.1: DioOrdersRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';

import 'contract.dart';

/// The fields of an `Order` fixture the app reads, one by one.
void expectOrder(Order order, Map<String, dynamic> json) {
  expect(order.id, json['id']);
  expect(order.orderNumber, json['order_number']);
  expect(order.status.wire, json['status']);
  expect(order.cancelReason?.wire, json['cancel_reason']);
  expect(order.paymentMethod.wire, json['payment_method']);
  expect(order.cliq == null, json['cliq'] == null);
  expect(order.discount == null, json['discount'] == null);
  expect(order.esim == null, json['esim'] == null);
  expect(order.paidAt == null, json['paid_at'] == null);
  final esim = json['esim'] as Map<String, dynamic>?;
  if (esim != null) {
    final install = esim['install'] as Map<String, dynamic>;
    expect(order.esim!.install.available, install['available']);
    expect(order.esim!.usage == null, esim['usage'] == null);
  }
}

final ordersContract = RepositoryContract<DioOrdersRepository>(
  name: 'DioOrdersRepository',
  build: DioOrdersRepository.new,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/esims',
      call: (repo, c) =>
          repo.list(page: c.fixture == 'esims_list_page2.json' ? 2 : 1),
      successes: const [
        SuccessCase('esims_list.json'),
        SuccessCase('esims_list_page2.json'),
        SuccessCase('esims_empty.json'),
      ],
      verify: (result, c) {
        final page = result! as OrderPage;
        final rows = c.data['items'] as List;
        expect(page.items, hasLength(rows.length), reason: 'a row was dropped');
        for (final (i, row) in rows.cast<Map<String, dynamic>>().indexed) {
          expectOrder(page.items[i], row);
        }
        final pagination = c.data['pagination'] as Map;
        expect(page.pagination.page, pagination['page']);
        expect(page.pagination.perPage, pagination['per_page']);
        expect(page.pagination.total, pagination['total']);
        expect(page.pagination.hasMore, pagination['has_more']);
      },
    ),
    EndpointContract(
      method: 'GET',
      path: '/esims/{id}',
      call: (repo, c) => repo.get((c.data['order'] as Map)['id'] as int),
      successes: [
        for (final name in {
          ...MockOrdersRepository.fixtureById.values,
        }.where((n) => n.startsWith('esim_')))
          SuccessCase(name),
      ],
      errors: const {'order_not_found'},
      verify: (result, c) => expectOrder(
        result! as Order,
        c.data['order'] as Map<String, dynamic>,
      ),
    ),
  ],
);

void main() => runContract(ordersContract);
