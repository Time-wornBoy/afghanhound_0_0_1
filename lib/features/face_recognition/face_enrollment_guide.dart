// ignore_for_file: non_constant_identifier_names, constant_identifier_names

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
    final obj_Color = Enrollment.IsHolding || Enrollment.IsComplete
        ? Colors.greenAccent
        : Colors.amberAccent;
    final str_Time = Enrollment.RemainingSeconds.toStringAsFixed(1);
    const double dbl_BandHeight = 76;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (obj_Context, obj_Constraints) {
          final bool bool_Compact = obj_Constraints.maxHeight < 400;
          return Stack(
            fit: StackFit.expand,
            children: [
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: dbl_BandHeight,
                child: ColoredBox(color: Colors.black54),
              ),
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: dbl_BandHeight,
                child: ColoredBox(color: Colors.black54),
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                height: dbl_BandHeight - 16,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: obj_Constraints.maxWidth - 24,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                                    fontSize: bool_Compact ? 16 : 18,
                                    height: 1.2,
                                    fontWeight: FontWeight.bold,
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
                top: dbl_BandHeight + 8,
                bottom: dbl_BandHeight + 8,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: obj_Constraints.maxWidth - 32,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          Status,
                          textAlign: TextAlign.center,
                          IsOutlined: true,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: bool_Compact ? 16 : 18,
                            height: 1.2,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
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
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
