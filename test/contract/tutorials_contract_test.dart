// T-R.1: DioTutorialsRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/esims/data/tutorials_repository.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';

import 'contract.dart';

TutorialPlatform _platformOf(SuccessCase c) => c.fixture.contains('android')
    ? TutorialPlatform.android
    : TutorialPlatform.ios;

final tutorialsContract = RepositoryContract<DioTutorialsRepository>(
  name: 'DioTutorialsRepository',
  build: DioTutorialsRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/tutorials',
      call: (repo, c) => repo.fetch(platform: _platformOf(c)),
      successes: const [
        SuccessCase('tutorials_install_ios.json'),
        SuccessCase('tutorials_install_ios_en.json'),
        SuccessCase('tutorials_install_android.json'),
        SuccessCase('tutorials_install_android_en.json'),
      ],
      verify: (result, c) {
        final items = result! as List<Tutorial>;
        final rows = c.data['items'] as List;
        expect(items, hasLength(rows.length), reason: 'a row was dropped');
        for (final (i, row) in rows.cast<Map<String, dynamic>>().indexed) {
          expect(items[i].id, row['id']);
          expect(items[i].title, row['title']);
          expect(items[i].platform.wire, row['platform']);
          expect(items[i].stage.wire, row['stage']);
        }
      },
    ),
  ],
);

void main() => runContract(tutorialsContract);
