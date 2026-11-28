# 얼굴인식 모델 설치와 출처

대용량 모델 바이너리는 Git에서 제외합니다. 소스를 내려받은 뒤 아래 세 파일을 별도로 준비해야 앱의 에셋 빌드와 테스트를 실행할 수 있습니다. 모델은 앱이 사용하는 파일명과 형식으로 배치해야 하며, 다른 버전으로 교체할 때는 전처리와 저장된 특징값의 호환성도 검토해야 합니다.

## 설치

1. 아래 MobileFaceNet·CavaFace의 다운로드 ZIP에서 float TFLite 모델을 추출하고 각각 `assets/models/mobile_facenet.tflite`, `assets/models/cavaface.tflite`로 배치합니다.
2. OpenCV Zoo의 SFace 모델 `face_recognition_sface_2021dec.onnx`를 내려받아 `assets/models/sface.onnx`로 배치합니다. Git LFS 포인터 텍스트가 아니라 실제 ONNX 바이너리인지 크기와 해시를 확인합니다.
3. 다음 명령으로 **압축을 푼 모델 파일**의 SHA-256을 아래 값과 대조합니다. 해시는 ZIP 파일의 해시가 아닙니다.

```powershell
Get-FileHash -Algorithm SHA256 assets/models/mobile_facenet.tflite
Get-FileHash -Algorithm SHA256 assets/models/cavaface.tflite
Get-FileHash -Algorithm SHA256 assets/models/sface.onnx
```

확인한 파일 크기는 각각 3,988,392 / 262,099,184 / 38,696,353바이트입니다. 2026-11-28 문서 정리 시 로컬 파일 세 개의 해시가 아래 기록과 일치함을 확인했습니다. 출처·고지 파일을 함께 보관하며, 실제 모델을 저장소에 추가하지 않습니다.

## MobileFaceNet

- Publisher: Qualcomm AI Hub, based on foamliu/MobileFaceNet.
- Model release: v0.65.0, float TFLite, unmodified.
- Source: https://huggingface.co/qualcomm/MobileFaceNet/tree/9d7a0d02c785ad39965b781bac20913e3d418914
- Download: https://qaihub-public-assets.s3.us-west-2.amazonaws.com/qai-hub-models/models/mobile_facenet/releases/v0.65.0/mobile_facenet-tflite-float.zip
- SHA256: 2046ab776fba2ec7e420767ffe7eb74a7402a8412d3d7ea8b9f4ca8420e5f3d7
- License: see bundled publisher notice and Apache-2.0 text.

Actual input tensors: img1 and img2, float32 [1,3,112,112], RGB [0,1].
Output: embeddings, float32 [2,128]. The exported graph contains normalization
and original/flipped augmentation. Pass the same aligned face to both inputs,
take the first output row, and L2 normalize. Do not normalize RGB twice.

Five-point alignment targets are the upstream 112x112 square reference
(96x112 reference with x offset +8). Detection landmarks are supplied by ML Kit.
The image is rotated upright before alignment and is NOT selfie-mirrored for inference.

The initial cosine threshold (0.70) and runner-up margin (0.08) are deliberately
provisional app settings, not measured accuracy or vendor-recommended thresholds.
Calibrate using consenting users' same-person and different-person samples on
the target phone. Liveness is not implemented. Attendance writes are handled by
the app's consensus and attendance layers; see [recognition flow](../../docs/face_recognition.md).

## CavaFace

- Publisher: Qualcomm AI Hub; upstream cavalleria/cavaface, IR-SE-100.
- Release: v0.65.0, unmodified float TFLite, 262,099,184 bytes.
- Manifest: https://huggingface.co/qualcomm/CavaFace/tree/a179b8cbbe9805d4f39778eb05090f85d02b95d8
- Download: https://qaihub-public-assets.s3.us-west-2.amazonaws.com/qai-hub-models/models/cavaface/releases/v0.65.0/cavaface-tflite-float.zip
- SHA256: c8e8fd3f5a8053d624ecddd4c52f92cdd28dd27f8e670fb4f47a83740a353384
- Upstream license: MIT, bundled CavaFace-LICENSE.txt.
- Wrapper: https://github.com/qualcomm/ai-hub-models/blob/main/src/qai_hub_models/models/cavaface/model.py

Release metadata and actual graph: float32 NHWC [1,112,112,3] RGB [0,1],
output [1,512]. The wrapper contains (image*255-127.5)/128 normalization.
Reorder the common aligned NCHW image to NHWC without normalizing twice.
L2 normalize the resulting 512-dimensional vector. App cosine threshold 0.70
and margin 0.08 are provisional. Benchmark this large CPU model before production.

## SFace

- Publisher: OpenCV Zoo, face_recognition_sface_2021dec.onnx, 38,696,353 bytes.
- Source/download: https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface
- SHA256: 0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79
- License: Apache-2.0, bundled SFace-LICENSE.txt.
- Reference: https://github.com/opencv/opencv/blob/4.x/modules/objdetect/src/face_recognize.cpp

Input float32 NCHW [1,3,112,112], RGB [0,255]; output [1,128], L2 normalized
by this app. OpenCV blobFromImage uses scale=1, mean=0, swapRB=true on BGR.
The model includes normalization; do not feed RGB [0,1] directly. Use the same
five-point alignment reference as above. Android uses CPU ONNX Runtime 1.31.1
via a serial native worker and checks shapes at load. No network inference.
Cosine threshold 0.363 comes from the OpenCV SFace example; margin 0.08 is an
app setting. Both require calibration for ML Kit landmarks and this camera pipeline.

The models have separate weights, feature spaces, thresholds and stored keys.
Their errors are not assumed statistically independent. Majority agreement is
not an accuracy guarantee. A conflicting ID or ambiguous candidate blocks
automatic acceptance, even when two other models agree.
