// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_preprocessor.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Bundled model runs in a background isolate and storage round-trips on Android',
    (WidgetTester Obj_Tester) async {
      final Interpreter obj_Interpreter = await Interpreter.fromAsset(
        'assets/models/mobile_facenet.tflite',
      );
      final Interpreter obj_Cava = await Interpreter.fromAsset(
        'assets/models/cavaface.tflite',
        options: InterpreterOptions()..threads = 2,
      );
      const MethodChannel obj_Channel = MethodChannel('afghanhound/sface');
      const FlutterSecureStorage obj_Storage = FlutterSecureStorage();
      try {
        await obj_Channel.invokeMethod<void>('Initialize');
        expect(
          obj_Interpreter.getInputTensors().map((obj_Value) => obj_Value.shape),
          [
            [1, 3, 112, 112],
            [1, 3, 112, 112],
          ],
        );
        expect(obj_Interpreter.getOutputTensor(0).shape, [2, 128]);
        final Uint8List arr_Bytes = Uint8List(112 * 112 * 3 ~/ 2)
          ..fillRange(0, 112 * 112, 120)
          ..fillRange(112 * 112, 112 * 112 * 3 ~/ 2, 128);
        final FaceFrame obj_Frame = FaceFrame(
          Bytes: arr_Bytes,
          Width: 112,
          Height: 112,
          Rotation: 0,
          Points: FacePreprocessor.list_Reference,
        );
        final List<double> list_Embedding = await compute(
          FaceRecognitionService.RunInference,
          (Address: obj_Interpreter.address, Frame: obj_Frame),
        );
        expect(list_Embedding.length, 128);
        expect(list_Embedding.every((dbl_Value) => dbl_Value.isFinite), isTrue);
        expect(
          FaceMatcher.GetSimilarity(list_Embedding, list_Embedding),
          closeTo(1, 1e-6),
        );
        final Stopwatch obj_Timer = Stopwatch()..start();
        final Map<String, List<double>> dic_Embeddings =
            await FaceRecognitionService.GetAllInference((
              Address: obj_Interpreter.address,
              CavaAddress: obj_Cava.address,
              Frame: obj_Frame,
            ));
        obj_Timer.stop();
        debugPrint(
          'Three-model inference: ${obj_Timer.elapsedMilliseconds} ms',
        );
        expect(
          dic_Embeddings.keys.toSet(),
          FaceModel.All.map((obj_Model) => obj_Model.ID).toSet(),
        );
        for (final obj_Model in FaceModel.All) {
          final list_Value = dic_Embeddings[obj_Model.ID]!;
          expect(list_Value.length, obj_Model.Dimensions);
          expect(list_Value.every((dbl_Value) => dbl_Value.isFinite), isTrue);
          expect(
            list_Value.fold<double>(
              0,
              (dbl_Sum, dbl_Value) => dbl_Sum + dbl_Value * dbl_Value,
            ),
            closeTo(1, 1e-5),
          );
        }
        await obj_Storage.write(
          key: 'afghanhound.integration.smoke',
          value: 'round-trip',
        );
        expect(
          await obj_Storage.read(key: 'afghanhound.integration.smoke'),
          'round-trip',
        );
      } finally {
        obj_Interpreter.close();
        obj_Cava.close();
        await obj_Channel.invokeMethod<void>('Close');
        await obj_Storage.delete(key: 'afghanhound.integration.smoke');
      }
    },
  );
}
