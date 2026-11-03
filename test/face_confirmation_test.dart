// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_confirmation.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_confirmation_overlay.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_preprocessor.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';

List<double> GetVector(FaceModel Obj_Model, [int Int_Index = 0]) =>
    List.generate(
      Obj_Model.Dimensions,
      (int_Index) => int_Index == Int_Index ? 1.0 : 0.0,
    );
FaceFrame GetFrame(int Int_Rotation) => FaceFrame(
  Bytes: Uint8List.fromList([16, 60, 120, 235, 128, 128]),
  Width: 2,
  Height: 2,
  Rotation: Int_Rotation,
  Points: const [],
);

void main() {
  test('Frozen NV21 frame rotates and mirrors the same recognition pixels', () {
    List<int> GetRed(int Int_Rotation, bool Bool_Mirrored) {
      final arr_Pixels = FaceConfirmation.ConvertPixels((
        Frame: GetFrame(Int_Rotation),
        Mirrored: Bool_Mirrored,
      ));
      expect([
        for (int int_Index = 3; int_Index < arr_Pixels.length; int_Index += 4)
          arr_Pixels[int_Index],
      ], everyElement(255));
      return [
        for (int int_Index = 0; int_Index < arr_Pixels.length; int_Index += 4)
          arr_Pixels[int_Index],
      ];
    }

    expect(GetRed(0, false), [0, 51, 121, 255]);
    expect(GetRed(0, true), [51, 0, 255, 121]);
    expect(GetRed(90, false), [121, 0, 255, 51]);
    expect(GetRed(180, false), [255, 121, 51, 0]);
    expect(GetRed(270, false), [51, 255, 0, 121]);
  });
  for (final obj_Size in [const Size(320, 190), const Size(640, 240)]) {
    testWidgets('Confirmation fits $obj_Size and freezes candidate vectors', (
      obj_Tester,
    ) async {
      final dic_Embeddings = {
        for (final obj_Model in FaceModel.All)
          obj_Model.ID: GetVector(obj_Model),
      };
      final obj_Profile = FaceProfile(
        UserID: 'A',
        Name: '김태윤',
        Embedding: GetVector(FaceModel.Mobile),
      );
      late FaceConfirmation obj_Confirmation;
      await obj_Tester.runAsync(() async {
        obj_Confirmation = FaceConfirmation(
          obj_Profile,
          dic_Embeddings,
          GetFrame(0),
          true,
        );
        await obj_Confirmation.Snapshot;
      });
      dic_Embeddings[FaceModel.Mobile.ID]![0] = 0;
      expect(obj_Confirmation.Embeddings[FaceModel.Mobile.ID]![0], 1);
      expect(() => obj_Confirmation.Embeddings.clear(), throwsUnsupportedError);
      bool? bool_Answer;
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: obj_Size.width,
                height: obj_Size.height,
                child: FaceConfirmationOverlay(
                  Confirmation: obj_Confirmation,
                  IsSaving: false,
                  OnConfirm: (bool_Value) => bool_Answer = bool_Value,
                ),
              ),
            ),
          ),
        ),
      );
      await obj_Tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await obj_Tester.pumpAndSettle();
      expect(find.text('김태윤님이 맞습니까?'), findsOneWidget);
      await obj_Tester.ensureVisible(find.text('맞습니다'));
      await obj_Tester.tap(find.text('맞습니다'));
      expect(bool_Answer, isTrue);
      expect(obj_Tester.takeException(), isNull);
    });
  }
  testWidgets(
    'Full samples allow confirmation; incomplete samples retry; saving disables responses',
    (obj_Tester) async {
      for (final bool bool_Full in [true, false]) {
        final obj_Profile = FaceProfile(
          UserID: 'A',
          Name: '김태윤',
          Embeddings: List.generate(
            bool_Full ? 5 : 1,
            (_) => GetVector(FaceModel.Mobile),
          ),
        );
        late FaceConfirmation obj_Confirmation;
        await obj_Tester.runAsync(() async {
          obj_Confirmation = FaceConfirmation(
            obj_Profile,
            {
              for (final obj_Model
                  in (bool_Full ? FaceModel.All : [FaceModel.Mobile]))
                obj_Model.ID: GetVector(obj_Model),
            },
            GetFrame(0),
            true,
          );
          await obj_Confirmation.Snapshot;
        });
        expect(
          obj_Confirmation.ValidationMessage,
          bool_Full ? isNull : contains('다시 인식'),
        );
        await obj_Tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FaceConfirmationOverlay(
                Confirmation: obj_Confirmation,
                IsSaving: false,
                OnConfirm: (_) {},
              ),
            ),
          ),
        );
        await obj_Tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await obj_Tester.pumpAndSettle();
        expect(find.text('맞습니다'), bool_Full ? findsOneWidget : findsNothing);
        expect(find.text('다시 인식'), bool_Full ? findsNothing : findsOneWidget);
        await obj_Tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FaceConfirmationOverlay(
                Confirmation: obj_Confirmation,
                IsSaving: true,
                OnConfirm: (_) {},
              ),
            ),
          ),
        );
        await obj_Tester.pump();
        expect(
          obj_Tester.widget<TextButton>(find.byType(TextButton)).onPressed,
          isNull,
        );
      }
    },
  );
}
