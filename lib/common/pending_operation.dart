// ignore_for_file: non_constant_identifier_names
import 'dart:async';

/// A deadline releases the caller, but keeps the native operation locked until
/// it actually settles. A late result can never become a second result.
class PendingOperation<T> {
  PendingOperation({void Function()? OnSettled}) : _func_OnSettled = OnSettled;

  final void Function()? _func_OnSettled;
  Future<T>? _future_Pending;
  bool _bool_TimedOut = false;
  bool get IsPending => _future_Pending != null;
  bool get HasTimedOut => _bool_TimedOut;

  Future<T> GetResult(
    Future<T> Function() GetOperation, {
    required Duration Timeout,
  }) {
    if (IsPending) throw const OperationPendingException();
    _bool_TimedOut = false;
    final future_Operation = Future<T>.sync(GetOperation);
    _future_Pending = future_Operation;
    return future_Operation
        .whenComplete(() {
          _future_Pending = null;
          _bool_TimedOut = false;
          _func_OnSettled?.call();
        })
        .timeout(
          Timeout,
          onTimeout: () {
            _bool_TimedOut = true;
            throw TimeoutException('Operation deadline exceeded', Timeout);
          },
        );
  }

  Future<void> GetSettled() async {
    try {
      await _future_Pending;
    } catch (_) {
      // The original caller handles the error. Cleanup must still continue.
    }
  }
}

class OperationPendingException implements Exception {
  const OperationPendingException();
}
