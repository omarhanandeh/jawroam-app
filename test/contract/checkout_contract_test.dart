// T-R.1: DioCheckoutRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';

import 'contract.dart';
import 'orders_contract_test.dart' show expectOrder;

final checkoutContract = RepositoryContract<DioCheckoutRepository>(
  name: 'DioCheckoutRepository',
  build: DioCheckoutRepository.new,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/checkout/options',
      call: (repo, c) => repo.options(
        302,
        15,
        couponCode: c.fixture == 'checkout_options_coupon.json'
            ? 'SAVE10'
            : null,
      ),
      successes: [
        const SuccessCase('checkout_options.json'),
        ...SuccessCase.variantsOf('checkout_options_coupon.json'),
        ...SuccessCase.variantsOf('checkout_options_unavailable.json'),
      ],
      errors: const {'days_required', 'package_not_found', 'validation_failed'},
      verify: (result, c) {
        final options = result! as CheckoutOptions;
        final data = c.data;
        final package = data['package'] as Map;
        expect(options.package.packageId, package['package_id']);
        expect(options.package.offerId, package['offer_id']);
        final methods = data['methods'] as List;
        expect(options.methods, hasLength(methods.length));
        expect(options.contactPhone, (data['contact'] as Map?)?['phone']);
        final cliq = options.cliq!;
        final json = methods.single as Map<String, dynamic>;
        expect(cliq.available, json['available']);
        expect(cliq.unavailableReason?.wire, json['unavailable_reason']);
        expect(
          cliq.total.amount,
          num.parse('${(json['total'] as Map)['amount']}'),
        );

        switch (c.fixture) {
          case 'checkout_options_unavailable.json':
            expect(cliq.available, isFalse);
            expect(cliq.unavailableReason?.wire, c.variant);
          case 'checkout_options_coupon.json':
            final coupon = cliq.coupon!;
            expect(coupon.applied, c.variant == 'applied');
            expect(
              coupon.reason?.wire,
              c.variant == 'applied' ? isNull : c.variant,
            );
            expect(
              coupon.reason,
              isNot(CouponReason.unknown),
              reason: 'unknown reason',
            );
          default:
            expect(cliq.coupon, isNull);
        }
      },
    ),
    EndpointContract(
      method: 'POST',
      path: '/orders',
      call: (repo, c) => repo.createOrder(
        302,
        15,
        idempotencyKey: 'c0a8012e-7b1f-4c55-9d0e-3f2f6f1f9a10',
        couponCode: c.fixture == 'orders_create_coupon.json' ? 'SAVE10' : null,
      ),
      successes: const [
        SuccessCase('orders_create.json', status: 201),
        // A repeated purchase: the order it already created.
        SuccessCase('orders_create.json'),
        SuccessCase('orders_create_coupon.json', status: 201),
      ],
      errors: const {
        'cliq_daily_limit',
        'cliq_disabled',
        'cliq_jordan_only',
        'cliq_unavailable',
        'coupon_customer_limit',
        'coupon_expired',
        'coupon_invalid',
        'coupon_not_for_package',
        'coupon_not_for_payment_method',
        'coupon_used_up',
        'currency_unavailable',
        'days_required',
        'package_not_found',
        'package_not_supported',
        'validation_failed',
      },
      verify: (result, c) {
        final order = result! as Order;
        expectOrder(order, c.data['order'] as Map<String, dynamic>);
        expect(order.status, OrderStatus.awaitingPayment);
        expect(order.cliq, isNotNull);
      },
    ),
  ],
);

void main() => runContract(checkoutContract);
