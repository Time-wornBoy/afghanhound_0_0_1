// ignore_for_file: non_constant_identifier_names
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/pending_operation.dart';

void main() {
  testWidgets(
    'Deadlines preserve the native lock until a late failure settles',
    (Obj_Tester) async {
      final obj_Gate = Completer<int>();
      int int_Settled = 0;
      final obj_Operation = PendingOperation<int>(
        OnSettled: () => int_Settled++,
      );
      final future_Result = obj_Operation.GetResult(
        () => obj_Gate.future,
        Timeout: const Duration(seconds: 1),
      );
      final future_Expectation = expectLater(
        future_Result,
        throwsA(isA<TimeoutException>()),
      );
      await Obj_Tester.pump(const Duration(seconds: 2));
      await future_Expectation;
      expect(obj_Operation.IsPending, isTrue);
      expect(
        () => obj_Operation.GetResult(
          () async => 2,
          Timeout: const Duration(seconds: 1),
        ),
        throwsA(isA<OperationPendingException>()),
      );
      obj_Gate.completeError(StateError('native failure'));
      await Obj_Tester.pump();
      await obj_Operation.GetSettled();
      expect(obj_Operation.IsPending, isFalse);
      expect(int_Settled, 1);
      expect(
        await obj_Operation.GetResult(
          () async => 3,
          Timeout: const Duration(seconds: 1),
        ),
        3,
      );
      expect(Obj_Tester.takeException(), isNull);
    },
  );

  test('Synchronous failures release the lock for a later attempt', () async {
    final obj_Operation = PendingOperation<int>();
    await expectLater(
      obj_Operation.GetResult(
        () => throw StateError('failure'),
        Timeout: const Duration(seconds: 1),
      ),
      throwsStateError,
    );
    expect(obj_Operation.IsPending, isFalse);
    expect(
      await obj_Operation.GetResult(
        () async => 7,
        Timeout: const Duration(seconds: 1),
      ),
      7,
    );
  });
}
