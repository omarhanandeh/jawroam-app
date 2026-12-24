// The user's orders: `GET /esims` and `GET /esims/{id}` (API.md §6.4, §6.5).

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_delay.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/models/pagination.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart' show MockAuthRepository;
import '../../checkout/data/mock_order_book.dart';
import '../../checkout/domain/order.dart';

/// Reads the signed-in user's orders. Both methods throw `ApiException`
/// when the request fails.
abstract class OrdersRepository {
  /// One page of orders, newest first, optionally only those with
  /// [status].
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  });

  /// One order. Throws 404 `order_not_found` for an unknown id, or one that
  /// belongs to another user.
  Future<Order> get(int id);
}

/// How [MockOrdersRepository] moves an order on, one step every
/// [callsPerStep] reads of `GET /esims/{id}`, to exercise the polling on 06,
/// 06a and 11.1.1b.
enum MockOrderOutcome {
  /// `awaiting_payment` → `processing` → `ready` with
  /// `install.available = false` → `ready` with the install data.
  ready,

  /// `awaiting_payment` → `cancelled` (`cancel_reason: rejected`): an admin
  /// rejected the transfer.
  rejected,

  /// `awaiting_payment` → `processing` → `failed`.
  failed,
}

/// The mock's order progression.
class MockOrderProgression {
  const MockOrderProgression({
    this.callsPerStep = 2,
    this.outcome = MockOrderOutcome.ready,
    this.includeFixtures = false,
  }) : assert(callsPerStep > 0);

  /// The default: orders created in the mock move on; fixture orders stay as
  /// their files have them, so each detail state stays reachable.
  static const MockOrderProgression standard = MockOrderProgression();

  /// Nothing moves.
  static const MockOrderProgression off = MockOrderProgression(
    callsPerStep: 1 << 30,
  );

  /// Reads of `GET /esims/{id}` per step. With 2, reads 1–2 return
  /// `awaiting_payment`, 3–4 `processing`, and so on.
  final int callsPerStep;
  final MockOrderOutcome outcome;

  /// Whether the fixture orders that are `awaiting_payment` (1201, 1211)
  /// move on too.
  final bool includeFixtures;
}

/// Answers from the fixtures (`assets/mock_api/README.md`, "Orders").
///
/// - The list is the orders created in the mock ([MockOrderBook], newest
///   first), then the fixture orders of `esims_list.json` and
///   `esims_list_page2.json`, filtered by `status` and cut into pages of
///   [pageSize] (the fixtures' `per_page`, so "load more" is reachable with
///   few orders).
/// - The signed-in phone [emptyPhone] has no fixture orders (11.1a).
/// - `get` returns the order's fixture by id, or a created order, moved on
///   by the [progression]. The fixture order 1204 (ready, being prepared)
///   gets its install data after [MockOrderProgression.callsPerStep] reads,
///   as Roamify delivers late (11.1.1b's polling). Any other id is 404
///   `order_not_found`.
class MockOrdersRepository implements OrdersRepository {
  MockOrdersRepository(
    this._fixtures,
    this._book, {
    String? Function()? signedInPhone,
    this.progression = MockOrderProgression.standard,
  }) : _signedInPhone = signedInPhone ?? (() => null);

  final MockFixtures _fixtures;
  final MockOrderBook _book;
  final String? Function() _signedInPhone;
  final MockOrderProgression progression;

  /// The mock's page size.
  static const int pageSize = 5;

  /// Local digits of the phone whose account has no fixture orders.
  static const String emptyPhone = '790000006';

  /// `GET /esims/{id}` fixtures by id.
  static const Map<int, String> fixtureById = {
    1201: 'esim_awaiting_payment.json',
    1202: 'esim_processing.json',
    1203: 'esim_ready.json',
    1204: 'esim_ready_preparing.json',
    1205: 'esim_active_data.json',
    1206: 'esim_active_unlimited.json',
    1207: 'esim_active_no_usage.json',
    1208: 'esim_expired.json',
    1209: 'esim_cancelled.json',
    1210: 'esim_failed.json',
    1211: 'orders_create_coupon.json',
    1212: 'esim_agent.json',
  };

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) async {
    final local = await _signedIn();
    final all = <Map<String, dynamic>>[
      for (final order in _book.created) await _view(order),
      if (local != emptyPhone)
        for (final name in const ['esims_list.json', 'esims_list_page2.json'])
          for (final item in await _items(name))
            await _view(item, fixture: true),
    ];
    final matching = [
      for (final order in all)
        if (status == null || order['status'] == status.wire) order,
    ];
    final start = (page - 1) * pageSize;
    final items = start < 0 || start >= matching.length
        ? <Map<String, dynamic>>[]
        : matching.sublist(start, (start + pageSize).clamp(0, matching.length));

    final body = await _fixtures.load('esims_list.json');
    body['data'] = {
      'items': items,
      'pagination': {
        'page': page,
        'per_page': pageSize,
        'total': matching.length,
        'has_more': start + pageSize < matching.length,
      },
    };
    await MockDelay.wait();
    return ApiResponse.parse(body, OrderPage.fromJson).data;
  }

  @override
  Future<Order> get(int id) async {
    await _signedIn();
    final created = _book.find(id);
    final name = fixtureById[id];
    if (created == null && name == null) {
      return _fixtures.fail('order_not_found');
    }
    final body = await _fixtures.load(name ?? 'orders_create.json');
    final data = body['data'] as Map<String, dynamic>;
    final base = created ?? data['order'] as Map<String, dynamic>;
    data['order'] = await _view(base, fixture: created == null, poll: true);
    await MockDelay.wait();
    return ApiResponse.parse(body, Order.fromOrderData).data;
  }

  /// The app status of the created order [id] as it is now, without
  /// counting a read; `null` when the mock didn't create it.
  Future<String?> statusOf(int id) async {
    final created = _book.find(id);
    if (created == null) return null;
    return (await _view(created))['status'] as String?;
  }

  /// The `items` of the list fixture [name].
  Future<List<Map<String, dynamic>>> _items(String name) async {
    final data = (await _fixtures.load(name))['data'] as Map<String, dynamic>;
    return [for (final item in data['items'] as List) item];
  }

  /// [order] in its current state. With [poll], this read counts towards
  /// the next step.
  Future<Map<String, dynamic>> _view(
    Map<String, dynamic> order, {
    bool fixture = false,
    bool poll = false,
  }) async {
    // A deep copy: the book's maps are never changed.
    // Every order answers in the current language, created or fixture.
    final view = await _fixtures.localize(
      jsonDecode(jsonEncode(order)) as Map<String, dynamic>,
    );

    final id = view['id'] as int;
    final step = _book.pollCount(id) ~/ progression.callsPerStep;

    // A fixture order that's ready but still being prepared (1204) gets its
    // install data after one step, so 11.1.1b's polling ends.
    if (fixture && _preparing(view)) {
      if (poll) _book.countPoll(id);
      if (step > 0) view['esim'] = await _readyEsim(id);
      return view;
    }

    final moves =
        view['status'] == OrderStatus.awaitingPayment.wire &&
        (!fixture || progression.includeFixtures);
    if (!moves) return view;

    if (poll) _book.countPoll(id);
    return _step(view, step);
  }

  /// Whether [view] is `ready` without its install data.
  static bool _preparing(Map<String, dynamic> view) {
    if (view['status'] != OrderStatus.ready.wire) return false;
    final esim = view['esim'];
    final install = esim is Map ? esim['install'] : null;
    return install is Map && install['available'] != true;
  }

  /// The `esim` block of `esim_ready.json` (order 1203), with the install
  /// links of order [id].
  Future<Object?> _readyEsim(int id) async {
    final ready = await _fixtures.load('esim_ready.json');
    final esim = ((ready['data'] as Map)['order'] as Map)['esim'];
    return jsonDecode(jsonEncode(esim).replaceAll('1203', '$id'));
  }

  /// The order [view] (`awaiting_payment`) after [step] steps.
  Future<Map<String, dynamic>> _step(
    Map<String, dynamic> view,
    int step,
  ) async {
    if (step == 0) return view;
    final cliq = view['cliq'] as Map<String, dynamic>?;
    final paidAt =
        '${_book.now().toUtc().toIso8601String().split('.').first}'
        '+00:00';

    if (progression.outcome == MockOrderOutcome.rejected) {
      cliq?['status'] = 'rejected';
      return view
        ..['status'] = OrderStatus.cancelled.wire
        ..['cancel_reason'] = 'rejected';
    }

    cliq?['status'] = 'approved';
    view['paid_at'] = paidAt;
    if (step == 1) return view..['status'] = OrderStatus.processing.wire;
    if (progression.outcome == MockOrderOutcome.failed) {
      return view..['status'] = OrderStatus.failed.wire;
    }
    final id = view['id'] as int;
    if (step == 2) {
      final preparing = await _fixtures.load('esim_ready_preparing.json');
      view['esim'] = ((preparing['data'] as Map)['order'] as Map)['esim'];
    } else {
      view['esim'] = await _readyEsim(id);
    }
    return view..['status'] = OrderStatus.ready.wire;
  }

  /// The signed-in phone's local digits. Throws like the server's
  /// `auth.mobile` middleware for 🔒 calls.
  Future<String> _signedIn() async {
    final phone = _signedInPhone();
    if (phone == null) return _fixtures.fail(ApiErrorCode.unauthenticated);
    final local = MockAuthRepository.localDigits(phone);
    if (local == MockAuthRepository.suspendedPhone) {
      return _fixtures.fail(ApiErrorCode.accountSuspended);
    }
    return local;
  }
}

/// Calls the API.
class DioOrdersRepository implements OrdersRepository {
  DioOrdersRepository(this._dio);

  final Dio _dio;

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) => _get(
    '/esims',
    OrderPage.fromJson,
    query: {
      'page': page,
      'per_page': perPage.clamp(1, Pagination.maxPerPage),
      'status': ?status?.wire,
    },
  );

  @override
  Future<Order> get(int id) => _get('/esims/$id', Order.fromOrderData);

  Future<T> _get<T>(
    String path,
    T Function(Map<String, dynamic> data) parse, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.get<Object?>(path, queryParameters: query);
      return ApiResponse.parse(
        response.data,
        parse,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [OrdersRepository] for the current [ApiMode].
final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockOrdersRepository(
      ref.watch(mockFixturesProvider),
      ref.watch(mockOrderBookProvider),
      signedInPhone: () => ref.read(sessionProvider).user?.phone,
    ),
    ApiMode.real => DioOrdersRepository(ref.watch(dioProvider)),
  };
});
