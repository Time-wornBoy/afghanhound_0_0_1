// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_tour.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment_guide.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  tearDown(() => AppLanguage.LocaleValue.value = const Locale('ko'));
  for (final obj_Size in const [
    Size(320, 240),
    Size(360, 640),
    Size(800, 360),
    Size(1280, 800),
    Size(800, 1280),
  ]) {
    testWidgets('Guide keeps the face and controls clear at $obj_Size', (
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
      final obj_Painter = obj_Tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((obj_Widget) => obj_Widget.painter)
          .whereType<AppSpotlightPainter>()
          .single;
      final obj_Face = obj_Painter.Hole!;
      expect(obj_Painter.Oval, isTrue);
      expect(obj_Face.center.dx, closeTo(obj_Size.width / 2, 0.1));
      expect(obj_Face.width, greaterThan(0));
      expect(obj_Face.height, greaterThan(0));
      expect(find.text('화면에 얼굴을 맞춰 주세요.'), findsOneWidget);
      for (final str_Key in ['enrollment.progress', 'enrollment.stages']) {
        final obj_Bounds = obj_Tester.getRect(find.byKey(ValueKey(str_Key)));
        expect(obj_Bounds.overlaps(obj_Face), isFalse);
        expect(obj_Bounds.left, greaterThanOrEqualTo(0));
        expect(obj_Bounds.right, lessThanOrEqualTo(obj_Size.width));
        expect(obj_Bounds.bottom, lessThanOrEqualTo(obj_Size.height - 80));
      }
      expect(obj_Tester.takeException(), isNull);
    });
  }
  test('Half-second detection cadence completes after three stable frames', () {
    final obj_Enrollment = FaceEnrollment(
      FrameInterval: const Duration(milliseconds: 500),
    );
    final dt_Start = DateTime(2026);
    expect(obj_Enrollment.RemainingSeconds, 1);
    expect(obj_Enrollment.ValidatePose(0, dt_Start), isFalse);
    expect(
      obj_Enrollment.ValidatePose(
        0,
        dt_Start.add(const Duration(milliseconds: 500)),
      ),
      isFalse,
    );
    expect(obj_Enrollment.RemainingSeconds, 0.5);
    expect(
      obj_Enrollment.ValidatePose(0, dt_Start.add(const Duration(seconds: 1))),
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
  test('Delayed detection frames still complete the pose hold', () {
    final obj_Enrollment = FaceEnrollment(
      FrameInterval: const Duration(milliseconds: 500),
    );
    final dt_Start = DateTime(2026);
    expect(obj_Enrollment.ValidatePose(0, dt_Start), isFalse);
    expect(
      obj_Enrollment.ValidatePose(
        0,
        dt_Start.add(const Duration(milliseconds: 900)),
      ),
      isFalse,
    );
    expect(
      obj_Enrollment.ValidatePose(
        0,
        dt_Start.add(const Duration(milliseconds: 1800)),
      ),
      isTrue,
    );
    expect(
      obj_Enrollment.ValidatePose(0, dt_Start.add(const Duration(seconds: 4))),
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
      expect(find.text('정면'), findsOneWidget);
      expect(find.text('촬영 중'), findsOneWidget);
      expect(find.text('대기'), findsNWidgets(2));
      expect(
        Obj_Tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        ).value,
        0.5,
      );
      expect(Obj_Tester.takeException(), isNull);
      obj_Enrollment.ValidatePose(
        5,
        dt_Start.add(const Duration(milliseconds: 400)),
      );
      await ShowGuide();
      expect(find.text('자세 유지 잠시 멈춤'), findsOneWidget);
      expect(find.text('0.3초'), findsOneWidget);
      expect(
        Obj_Tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        ).value,
        0.5,
      );
      expect(Obj_Tester.takeException(), isNull);
    },
  );

  testWidgets('Stages advance automatically and finish all three poses', (
    WidgetTester Obj_Tester,
  ) async {
    final obj_Enrollment = FaceEnrollment();
    final dic_Embeddings = {
      for (final obj_Model in FaceModel.All)
        obj_Model.ID: List<double>.generate(
          obj_Model.Dimensions,
          (int_Index) => int_Index == 0 ? 1 : 0,
        ),
    };
    for (int int_Count = 0; int_Count <= 3; int_Count++) {
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: FaceEnrollmentGuide(
            Enrollment: obj_Enrollment,
            Status: obj_Enrollment.Guide,
          ),
        ),
      );
      expect(find.byIcon(Icons.check), findsNWidgets(int_Count));
      expect(find.text('완료'), findsNWidgets(int_Count));
      expect(find.byType(ButtonStyleButton), findsNothing);
      if (int_Count < 3) {
        expect(find.text('촬영 중'), findsOneWidget);
        obj_Enrollment.SetSample(dic_Embeddings);
      } else {
        expect(find.text('촬영 중'), findsNothing);
        expect(
          Obj_Tester.widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          ).value,
          1,
        );
      }
      expect(Obj_Tester.takeException(), isNull);
    }
  });

  testWidgets('English large text keeps the face clear and cancel tappable', (
    WidgetTester Obj_Tester,
  ) async {
    await AppLanguage.SetLanguage('en');
    await Obj_Tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => Obj_Tester.binding.setSurfaceSize(null));
    int int_CancelCount = 0;
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  bottom: 12,
                  left: 16,
                  child: IconButton(
                    onPressed: () => int_CancelCount++,
                    icon: const Icon(Icons.close),
                  ),
                ),
                FaceEnrollmentGuide(
                  Enrollment: FaceEnrollment(),
                  Status: '너무 많이 돌리셨습니다. 정면 쪽으로 조금 돌아와 주세요.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Front · Position your face'), findsOneWidget);
    expect(find.textContaining('You turned too far.'), findsOneWidget);
    await Obj_Tester.tap(find.byIcon(Icons.close));
    expect(int_CancelCount, 1);
    expect(Obj_Tester.takeException(), isNull);
  });
}
