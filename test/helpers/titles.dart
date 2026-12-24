// Package titles as the app builds them: every " • " part in its own
// directional isolate (`PackageTitle.build`).

import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/utils/package_title.dart';

/// [plain] ("تركيا • 5 GB • 7 أيام") with the isolates the app adds.
String isolatedTitle(String plain) => plain
    .split(' • ')
    .map(
      (part) => RegExp(r'^\d+(\.\d+)? (GB|MB)$').hasMatch(part)
          ? PackageTitle.isolateData(part)
          : autoIsolate(part),
    )
    .join(' • ');
