// Forces an update on 426 `update_required` (API.md §1.7).

import 'package:dio/dio.dart';

import '../api_exception.dart';
import 'api_error_interceptor.dart';

/// Calls [onUpdateRequired] on `426 update_required`. The error still
/// reaches the caller.
class UpdateRequiredInterceptor extends Interceptor {
  UpdateRequiredInterceptor({required this.onUpdateRequired});

  final void Function() onUpdateRequired;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final e = err.apiException;
    if (e.statusCode == 426 && e.errorCode == ApiErrorCode.updateRequired) {
      onUpdateRequired();
    }
    handler.next(err);
  }
}
