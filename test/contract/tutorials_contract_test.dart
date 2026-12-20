// T-R.1: DioTutorialsRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/esims/data/tutorials_repository.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';

import 'contract.dart';

TutorialPlatform _platformOf(SuccessCase c) => c.fixture.contains('android')
    ? TutorialPlatform.android
    : TutorialPlatform.ios;

/// The brand a `tutorials_install_android_<brand>.json` answers.
String? _brandOf(SuccessCase c) =>
    RegExp(r'^tutorials_install_android_(?!en\.)([a-z0-9-]+?)(?:_en)?\.json$')
        .firstMatch(c.fixture)
        ?.group(1);

const _brands = ['samsung', 'xiaomi', 'honor'];

final tutorialsContract = RepositoryContract<DioTutorialsRepository>(
  name: 'DioTutorialsRepository',
  build: DioTutorialsRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/tutorials',
      call: (repo, c) => repo.fetch(
        platform: _platformOf(c),
        brand: _brandOf(c),
        phoneLanguage: 'ar',
      ),
      successes: [
        const SuccessCase('tutorials_install_ios.json'),
        const SuccessCase('tutorials_install_ios_en.json'),
        const SuccessCase('tutorials_install_android.json'),
        const SuccessCase('tutorials_install_android_en.json'),
        for (final brand in _brands) ...[
          SuccessCase('tutorials_install_android_$brand.json'),
          SuccessCase('tutorials_install_android_${brand}_en.json'),
        ],
      ],
      verify: (result, c) {
        final list = result! as TutorialList;
        final items = list.items;
        final rows = c.data['items'] as List;
        expect(items, hasLength(rows.length), reason: 'a row was dropped');
        for (final (i, row) in rows.cast<Map<String, dynamic>>().indexed) {
          expect(items[i].id, row['id']);
          expect(items[i].title, row['title']);
          expect(items[i].platform.wire, row['platform']);
          expect(items[i].stage.wire, row['stage']);
          expect(items[i].brand?.slug, (row['brand'] as Map?)?['slug']);
        }
        final brands = (c.data['brands'] as List).cast<Map<String, dynamic>>();
        expect(list.brands.map((b) => b.slug), brands.map((b) => b['slug']));
        expect(list.brands.map((b) => b.name), brands.map((b) => b['name']));
        final brand = _brandOf(c);
        if (brand != null) expect(items.first.brand?.slug, brand);
      },
    ),
  ],
);

void main() => runContract(tutorialsContract);
