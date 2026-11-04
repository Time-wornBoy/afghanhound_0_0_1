// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';

import 'face_enrollment.dart';

class FaceEnrollmentGuide extends StatelessWidget {
  const FaceEnrollmentGuide({
    super.key,
    required this.Enrollment,
    required this.Status,
  });

  final FaceEnrollment Enrollment;
  final String Status;

  @override
  Widget build(BuildContext Obj_Context) {
    final Color obj_Color = Enrollment.IsHolding || Enrollment.IsComplete
        ? Colors.greenAccent
        : Colors.amberAccent;
    final String str_Time = Enrollment.RemainingSeconds.toStringAsFixed(1);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (obj_Context, obj_Constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              if (obj_Constraints.maxHeight > 280)
                Center(
                  child: FractionallySizedBox(
                    widthFactor: 0.64,
                    heightFactor: 0.58,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(200),
                        border: Border.all(color: obj_Color, width: 2),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    for (int int_Index = 0; int_Index < 3; int_Index++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: int_Index == Enrollment.Count
                                  ? obj_Color
                                  : Colors.white38,
                            ),
                          ),
                          child: AppText(
                            'enrollment.pose_status',
                            Parameters: {
                              'direction': const ['정면', '왼쪽', '오른쪽'][int_Index],
                              'state': int_Index < Enrollment.Count
                                  ? '완료'
                                  : int_Index == Enrollment.Count
                                  ? '촬영 중'
                                  : '대기',
                            },
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: int_Index < Enrollment.Count
                                  ? Colors.greenAccent
                                  : Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox.expand(
                              child: CircularProgressIndicator(
                                value: Enrollment.IsComplete
                                    ? 1
                                    : Enrollment.Progress,
                                color: obj_Color,
                                backgroundColor: Colors.white24,
                                strokeWidth: 4,
                                semanticsLabel: AppLanguage.GetText(
                                  'message.progress_while_holding_your_pose',
                                ),
                              ),
                            ),
                            AppText(
                              Enrollment.IsComplete ? '완료' : '$str_Time초',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              Enrollment.IsComplete
                                  ? '촬영 완료'
                                  : Enrollment.Progress >= 1
                                  ? '촬영 처리 중'
                                  : Enrollment.IsHolding
                                  ? '촬영까지 $str_Time초'
                                  : Enrollment.Progress > 0
                                  ? '자세 유지 잠시 멈춤'
                                  : '자세를 맞추면 촬영됩니다',
                              style: TextStyle(
                                color: obj_Color,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AppText(
                              Status,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (Enrollment.TurnDirection != 0)
                        Icon(
                          Enrollment.TurnDirection < 0
                              ? Icons.arrow_back
                              : Icons.arrow_forward,
                          color: obj_Color,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
