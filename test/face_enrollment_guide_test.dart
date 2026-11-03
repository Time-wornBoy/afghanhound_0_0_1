// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment_guide.dart';

void main() {
  test('Brief drift pauses elapsed time; sustained drift resets it', () {
    final obj_Enrollment = FaceEnrollment();
    final dt_Start = DateTime(2026);
    bool ValidateAt(int Int_Milliseconds, double dbl_Yaw) =>
        obj_Enrollment.ValidatePose(
          dbl_Yaw,
          dt_Start.add(Duration(milliseconds: Int_Milliseconds)),
        );
    ValidateAt(0, 0);
    ValidateAt(300, 0);
    expect(obj_Enrollment.Progress, 0.5);
    expect(ValidateAt(400, 5), isFalse);
    expect(obj_Enrollment.IsHolding, isFalse);
    expect(obj_Enrollment.Progress, 0.5);
    expect(ValidateAt(500, 0), isFalse);
    expect(obj_Enrollment.RemainingSeconds, 0.3);
    expect(ValidateAt(800, 0), isTrue);
    obj_Enrollment.ResetStability();
    ValidateAt(1000, 0);
    ValidateAt(1200, 0);
    ValidateAt(1300, 5);
    ValidateAt(1500, 5);
    expect(obj_Enrollment.Progress, 0);
    expect(ValidateAt(1600, 0), isFalse);
    expect(obj_Enrollment.RemainingSeconds, 0.6);
  });

  testWidgets(
    'Guide shows countdown and paused state without overflow in compact preview',
    (WidgetTester Obj_Tester) async {
      final obj_Enrollment = FaceEnrollment();
      final dt_Start = DateTime(2026);
      obj_Enrollment.ValidatePose(0, dt_Start);
      obj_Enrollment.ValidatePose(
        0,
        dt_Start.add(const Duration(milliseconds: 300)),
      );
      Future<void> ShowGuide() async {
        await Obj_Tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  height: 240,
                  child: FaceEnrollmentGuide(
                    Enrollment: obj_Enrollment,
                    Status: obj_Enrollment.PoseGuide,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      await ShowGuide();
      expect(find.text('촬영까지 0.3초'), findsOneWidget);
      expect(find.text('정면 촬영 중'), findsOneWidget);
      expect(find.text('왼쪽 대기'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
      obj_Enrollment.ValidatePose(
        5,
        dt_Start.add(const Duration(milliseconds: 400)),
      );
      await ShowGuide();
      expect(find.text('자세 유지 잠시 멈춤'), findsOneWidget);
      expect(find.text('0.3초'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
