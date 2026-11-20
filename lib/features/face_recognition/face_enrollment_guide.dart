// ignore_for_file: non_constant_identifier_names, constant_identifier_names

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
  static const Color _obj_Background = Color(0xFF111A24);
  static const Color _obj_ReadyColor = Color(0xFF4ADE80);
  static const Color _obj_WaitingColor = Color(0xFFFBBF24);
  static const List<String> _list_Directions = ['정면', '왼쪽', '오른쪽'];

  Widget GetHeading(bool Bool_Compact) {
    final str_State = Enrollment.Progress >= 1
        ? 'message.processing_capture'
        : Enrollment.IsHolding
        ? 'enrollment.hold_pose'
        : 'enrollment.align_pose';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(
          Enrollment.IsComplete
              ? 'message.capture_complete'
              : 'enrollment.pose_heading',
          Parameters: {
            'direction': _list_Directions[Enrollment.Count.clamp(0, 2)],
            'state': str_State,
          },
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: Bool_Compact ? 24 : 30,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        AppText(
          Status,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFDFE7EF),
            fontSize: 18,
            height: 1.45,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget GetProgress(Color Obj_Color) {
    final str_Time = Enrollment.RemainingSeconds.toStringAsFixed(1);
    final bool bool_Paused = !Enrollment.IsHolding && Enrollment.Progress > 0;
    final str_Message = Enrollment.IsComplete
        ? 'message.capture_complete'
        : Enrollment.Progress >= 1
        ? 'message.processing_capture'
        : Enrollment.IsHolding
        ? 'message.capture_in_s'
        : bool_Paused
        ? 'message.pose_hold_paused'
        : 'message.adjust_your_pose_to_capture';
    return Container(
      key: const ValueKey('enrollment.progress'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: _obj_Background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF344552)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            str_Message,
            Parameters: {'seconds': str_Time},
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Obj_Color,
              fontSize: 22,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (bool_Paused && !Enrollment.IsComplete) ...[
            const SizedBox(height: 4),
            AppText(
              'message.s',
              Parameters: {'seconds': str_Time},
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: Enrollment.IsComplete ? 1 : Enrollment.Progress,
              minHeight: 8,
              color: Obj_Color,
              backgroundColor: const Color(0xFF344552),
              semanticsLabel: AppLanguage.GetText(
                'message.progress_while_holding_your_pose',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget GetStages() => Row(
    key: const ValueKey('enrollment.stages'),
    children: [
      for (int int_Index = 0; int_Index < 3; int_Index++) ...[
        if (int_Index > 0) const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            selected: int_Index == Enrollment.Count,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              decoration: BoxDecoration(
                color: int_Index < Enrollment.Count
                    ? const Color(0xFF163C32)
                    : int_Index == Enrollment.Count
                    ? const Color(0xFF246BCE)
                    : const Color(0xFF273744),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (int_Index < Enrollment.Count) ...[
                        const Icon(
                          Icons.check,
                          size: 18,
                          color: _obj_ReadyColor,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: AppText(
                          _list_Directions[int_Index],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: int_Index < Enrollment.Count
                                ? _obj_ReadyColor
                                : Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    int_Index < Enrollment.Count
                        ? '완료'
                        : int_Index == Enrollment.Count
                        ? '촬영 중'
                        : '대기',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget GetPanel(Rect Obj_Bounds, Widget Obj_Child) => Positioned.fromRect(
    rect: Obj_Bounds,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: Obj_Bounds.width, child: Obj_Child),
      ),
    ),
  );

  @override
  Widget build(BuildContext Obj_Context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (obj_Context, obj_Constraints) {
        final double dbl_Width = obj_Constraints.maxWidth;
        // The camera page owns the stop/cancel controls in the bottom 80 px.
        final double dbl_Height = math.max(1, obj_Constraints.maxHeight - 84);
        final bool bool_Compact =
            dbl_Height < 440 || dbl_Width > dbl_Height * 1.3;
        final obj_Color = Enrollment.IsHolding || Enrollment.IsComplete
            ? _obj_ReadyColor
            : _obj_WaitingColor;
        final Rect obj_Face;
        final Rect obj_Heading;
        final Rect obj_Progress;
        final Rect obj_Stages;
        if (bool_Compact) {
          // Keep the face at the camera's horizontal center in landscape too.
          final double dbl_FaceHeight = math.min(
            dbl_Height - 24,
            dbl_Width * .43,
          );
          final double dbl_FaceWidth = dbl_FaceHeight * .76;
          final double dbl_PanelWidth = math.max(
            1,
            (dbl_Width - dbl_FaceWidth) / 2 - 28,
          );
          obj_Face = Rect.fromCenter(
            center: Offset(dbl_Width / 2, dbl_Height / 2),
            width: dbl_FaceWidth,
            height: dbl_FaceHeight,
          );
          obj_Heading = Rect.fromLTWH(12, 12, dbl_PanelWidth, dbl_Height - 24);
          obj_Progress = Rect.fromLTWH(
            obj_Face.right + 16,
            12,
            dbl_PanelWidth,
            (dbl_Height - 36) * .6,
          );
          obj_Stages = Rect.fromLTWH(
            obj_Progress.left,
            obj_Progress.bottom + 12,
            dbl_PanelWidth,
            dbl_Height - obj_Progress.bottom - 24,
          );
        } else {
          final double dbl_PanelWidth = math.min(440, dbl_Width - 32);
          final double dbl_HeadingHeight = math.min(132, dbl_Height * .2);
          final double dbl_FooterHeight = math.min(208, dbl_Height * .4);
          final double dbl_FaceAreaHeight =
              dbl_Height - dbl_HeadingHeight - dbl_FooterHeight - 32;
          final double dbl_FaceHeight = math.min(
            dbl_FaceAreaHeight,
            dbl_Width * .64 / .76,
          );
          obj_Face = Rect.fromCenter(
            center: Offset(
              dbl_Width / 2,
              dbl_HeadingHeight + 16 + dbl_FaceAreaHeight / 2,
            ),
            width: dbl_FaceHeight * .76,
            height: dbl_FaceHeight,
          );
          obj_Heading = Rect.fromLTWH(
            24,
            12,
            dbl_Width - 48,
            dbl_HeadingHeight - 12,
          );
          obj_Progress = Rect.fromLTWH(
            (dbl_Width - dbl_PanelWidth) / 2,
            dbl_Height - dbl_FooterHeight,
            dbl_PanelWidth,
            dbl_FooterHeight * .56,
          );
          obj_Stages = Rect.fromLTWH(
            obj_Progress.left,
            obj_Progress.bottom + 12,
            dbl_PanelWidth,
            dbl_FooterHeight * .44 - 12,
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: AppSpotlightPainter(
                Hole: obj_Face,
                Oval: true,
                ColorValue: obj_Color,
                BackgroundColor: const Color(0xEB111A24),
              ),
            ),
            GetPanel(obj_Heading, GetHeading(bool_Compact || dbl_Width < 600)),
            GetPanel(obj_Progress, GetProgress(obj_Color)),
            GetPanel(obj_Stages, GetStages()),
          ],
        );
      },
    ),
  );
}
