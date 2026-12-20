// The install guides: `GET /tutorials?platform=&stage=&brand=&phone_language=`
// (API.md §3.5). A public endpoint (🔓).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/tutorial.dart';

/// Reads the published guides. Throws `ApiException` when the request
/// fails.
abstract class TutorialsRepository {
  /// The guides for [platform] (`ios` or `android`; the server adds the
  /// `all` ones) at [stage], in the server's order, with the brands that
  /// have Android guides. [platform] is always sent, so Help can open the
  /// other phone's guide too.
  ///
  /// [brand] is a brand slug (Android only; the server ignores it on iOS,
  /// and an unknown one is the same as none): its guides come first.
  /// [phoneLanguage] (`ar` or `en`) picks the guide whose screenshots match
  /// the phone's own language.
  Future<TutorialList> fetch({
    required TutorialPlatform platform,
    TutorialStage stage = TutorialStage.install,
    String? brand,
    String? phoneLanguage,
  });
}

/// Answers from `tutorials_install_<platform>.json` (`_en` in English, as
/// the server localises `title` and `body`). On Android, a [brand] in that
/// file's `brands` answers from `tutorials_install_android_<brand>.json`
/// instead (the brand's guide first); any other brand is the same as none.
/// The fixtures have one guide per phone language, so [phoneLanguage]
/// changes nothing. Any stage other than `install` has no guides in the
/// mock: `items: []` and `brands: []`.
class MockTutorialsRepository implements TutorialsRepository {
  MockTutorialsRepository(this._fixtures);

  final MockFixtures _fixtures;

  @override
  Future<TutorialList> fetch({
    required TutorialPlatform platform,
    TutorialStage stage = TutorialStage.install,
    String? brand,
    String? phoneLanguage,
  }) async {
    final phone = platform == TutorialPlatform.ios ? 'ios' : 'android';
    final suffix = _fixtures.languageCode?.call() == 'en' ? '_en' : '';
    final list = await _fixtures.data(
      'tutorials_install_$phone$suffix.json',
      TutorialList.fromJson,
    );
    if (stage != TutorialStage.install) return const TutorialList([]);
    final listed = DeviceBrand.find(list.brands, brand);
    if (phone == 'ios' || listed == null) return list;
    return _fixtures.data(
      'tutorials_install_android_${listed.slug}$suffix.json',
      TutorialList.fromJson,
    );
  }
}

/// Calls the API.
class DioTutorialsRepository implements TutorialsRepository {
  DioTutorialsRepository(this._dio);

  final Dio _dio;

  @override
  Future<TutorialList> fetch({
    required TutorialPlatform platform,
    TutorialStage stage = TutorialStage.install,
    String? brand,
    String? phoneLanguage,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/tutorials',
        queryParameters: {
          if (platform == TutorialPlatform.ios ||
              platform == TutorialPlatform.android)
            'platform': platform.wire,
          if (stage != TutorialStage.unknown) 'stage': stage.wire,
          'brand': ?brand,
          'phone_language': ?phoneLanguage,
        },
      );
      return ApiResponse.parse(
        response.data,
        TutorialList.fromJson,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [TutorialsRepository] for the current [ApiMode].
final tutorialsRepositoryProvider = Provider<TutorialsRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockTutorialsRepository(ref.watch(mockFixturesProvider)),
    ApiMode.real => DioTutorialsRepository(ref.watch(dioProvider)),
  };
});
