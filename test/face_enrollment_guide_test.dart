// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/app_tour.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment_guide.dart';

void main() {
  for (final obj_Size in const [
    Size(320, 240),
    Size(360, 640),
    Size(800, 360),
    Size(1280, 800),
    Size(800, 1280),
  ]) {
    testWidgets('Face opening keeps portrait proportions at $obj_Size', (
      obj_Tester,
    ) async {
      await obj_Tester.binding.setSurfaceSize(obj_Size);
      addTearDown(() => obj_Tester.binding.setSurfaceSize(null));
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: FaceEnrollmentGuide(
            Enrollment: FaceEnrollment(),
            Status: '정면을 바라봐 주세요.',
          ),
        ),
      );
      final obj_Paint = obj_Tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .singleWhere(
            (obj_Widget) => obj_Widget.painter is AppSpotlightPainter,
          );
      final obj_Hole = (obj_Paint.painter! as AppSpotlightPainter).Hole!;
      expect(obj_Hole.width / obj_Hole.height, closeTo(.75, .001));
      expect(obj_Hole.width, lessThanOrEqualTo(320));
      expect(obj_Hole.left, greaterThanOrEqualTo(0));
      expect(obj_Hole.right, lessThanOrEqualTo(obj_Size.width));
      expect(obj_Hole.bottom, lessThanOrEqualTo(obj_Size.height));
      expect(obj_Tester.takeException(), isNull);
    });
  }
  test('One-second detection cadence completes after three stable frames', () {
    final obj_Enrollment = FaceEnrollment(
      FrameInterval: const Duration(seconds: 1),
    );
    final dt_Start = DateTime(2026);
    expect(obj_Enrollment.RemainingSeconds, 2);
    expect(obj_Enrollment.ValidatePose(0, dt_Start), isFalse);
    expect(
      obj_Enrollment.ValidatePose(0, dt_Start.add(const Duration(seconds: 1))),
      isFalse,
    );
    expect(obj_Enrollment.RemainingSeconds, 1);
    expect(
      obj_Enrollment.ValidatePose(0, dt_Start.add(const Duration(seconds: 2))),
      isTrue,
    );
    obj_Enrollment.ResetStability();
    obj_Enrollment.ValidatePose(0, dt_Start);
    expect(
      obj_Enrollment.ValidatePose(0, dt_Start.add(const Duration(seconds: 3))),
      isFalse,
    );
    expect(obj_Enrollment.Progress, 0);
  });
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
