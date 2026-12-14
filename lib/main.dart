import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/network/dio_provider.dart';
import 'core/storage/prefs.dart';
import 'core/utils/device_info.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (clientInfo, prefs) = await (
    loadClientInfo(),
    SharedPreferences.getInstance(),
  ).wait;
  runApp(
    ProviderScope(
      overrides: [
        clientInfoProvider.overrideWithValue(clientInfo),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const JawroamApp(),
    ),
  );
}
