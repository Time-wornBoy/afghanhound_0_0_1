# MobileFaceNet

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
the target phone. This prototype does not implement liveness or attendance writes.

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
