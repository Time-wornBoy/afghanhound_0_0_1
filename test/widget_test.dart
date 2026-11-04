// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:afghanhound_0_0_1/main.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_page.dart';

void main() {
  testWidgets('App opens intro without starting the camera', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(FaceDetectionPage), findsNothing);
    expect(find.text('출퇴근 간편체크'), findsOneWidget);
    expect(find.text('체크하기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
