// ignore_for_file: non_constant_identifier_names
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_tour.dart';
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
    final obj_Color = Enrollment.IsHolding || Enrollment.IsComplete
        ? Colors.greenAccent
        : Colors.amberAccent;
    final str_Time = Enrollment.RemainingSeconds.toStringAsFixed(1);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (obj_Context, obj_Constraints) {
          final bool bool_Compact = obj_Constraints.maxHeight < 400;
          // Keep the face opening portrait-shaped even on wide tablet screens.
          final double dbl_Width = math.min(
            320.0,
            math.min(
              obj_Constraints.maxWidth * .72,
              obj_Constraints.maxHeight * .58 * .75,
            ),
          );
          final obj_Hole = Rect.fromCenter(
            center: Offset(
              obj_Constraints.maxWidth / 2,
              obj_Constraints.maxHeight * .6,
            ),
            width: dbl_Width,
            height: dbl_Width / .75,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: AppSpotlightPainter(
                  Hole: obj_Hole,
                  Oval: true,
                  ColorValue: obj_Color,
                ),
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: obj_Constraints.maxHeight * .36,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          Status,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: bool_Compact ? 20 : 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (int int_Index = 0; int_Index < 3; int_Index++)
                              Expanded(
                                child: AppText(
                                  'enrollment.pose_status',
                                  Parameters: {
                                    'direction': const [
                                      '정면',
                                      '왼쪽',
                                      '오른쪽',
                                    ][int_Index],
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
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: obj_Constraints.maxHeight * .53,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: bool_Compact ? 52 : 76,
                      height: bool_Compact ? 52 : 76,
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
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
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
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: obj_Color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
