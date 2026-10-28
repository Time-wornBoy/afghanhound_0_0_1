import 'package:flutter/material.dart';

/// 카메라 미리보기와 얼굴 검출 상태를 표시할 화면입니다.
class FaceDetectionPage extends StatelessWidget {
  const FaceDetectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('얼굴 검출')),
      body: const SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              '얼굴 검출 화면 준비 단계입니다.\n다음 단계에서 전면 카메라를 연결합니다.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
