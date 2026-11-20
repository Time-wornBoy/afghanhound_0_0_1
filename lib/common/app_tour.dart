// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'app_language.dart';

class AppTourStep {
  const AppTourStep(this.Target, this.Title, this.Description);
  final GlobalKey Target;
  final String Title;
  final String Description;
}

class AppTour {
  static Future<void> Show(
    BuildContext Obj_Context,
    List<AppTourStep> List_Steps,
  ) async {
    for (int int_Index = 0; int_Index < List_Steps.length;) {
      final obj_Step = List_Steps[int_Index];
      final obj_Target = obj_Step.Target.currentContext;
      if (obj_Target != null) {
        await Scrollable.ensureVisible(
          obj_Target,
          alignment: 0.15,
          duration: const Duration(milliseconds: 250),
        );
      }
      if (!Obj_Context.mounted) return;
      final int? int_Next = await showGeneralDialog<int>(
        context: Obj_Context,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: Duration.zero,
        pageBuilder: (obj_Context, _, _) => _AppTourDialog(
          Step: obj_Step,
          Index: int_Index,
          Count: List_Steps.length,
        ),
      );
      if (!Obj_Context.mounted ||
          int_Next == null ||
          int_Next >= List_Steps.length) {
        return;
      }
      int_Index = int_Next;
    }
  }
}

class _AppTourDialog extends StatelessWidget {
  const _AppTourDialog({
    required this.Step,
    required this.Index,
    required this.Count,
  });
  final AppTourStep Step;
  final int Index;
  final int Count;
  @override
  Widget build(BuildContext Obj_Context) => LayoutBuilder(
    builder: (obj_Context, obj_Constraints) {
      final obj_Box = Step.Target.currentContext?.findRenderObject();
      final obj_Rect = obj_Box is RenderBox && obj_Box.hasSize
          ? (obj_Box.localToGlobal(Offset.zero) & obj_Box.size).inflate(6)
          : null;
      final bool bool_Bottom =
          obj_Rect == null ||
          obj_Rect.center.dy < obj_Constraints.maxHeight / 2;
      return Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: AppSpotlightPainter(Hole: obj_Rect)),
            ),
            SafeArea(
              child: Align(
                alignment: bool_Bottom
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 520,
                      maxHeight: obj_Constraints.maxHeight * .48,
                    ),
                    child: Card(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${Index + 1} / $Count',
                              style: Theme.of(obj_Context).textTheme.labelLarge,
                            ),
                            AppText(
                              Step.Title,
                              style: Theme.of(obj_Context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 10),
                            AppText(Step.Description),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.pop(obj_Context),
                                  child: const AppText('tour.close'),
                                ),
                                if (Index > 0)
                                  OutlinedButton(
                                    onPressed: () =>
                                        Navigator.pop(obj_Context, Index - 1),
                                    child: const AppText('tour.previous'),
                                  ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(obj_Context, Index + 1),
                                  child: AppText(
                                    Index + 1 == Count
                                        ? 'tour.done'
                                        : 'tour.next',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class AppSpotlightPainter extends CustomPainter {
  const AppSpotlightPainter({
    this.Hole,
    this.Oval = false,
    this.ColorValue = Colors.white,
    this.BackgroundColor,
  });
  final Rect? Hole;
  final bool Oval;
  final Color ColorValue;
  final Color? BackgroundColor;
  @override
  void paint(Canvas Obj_Canvas, Size Obj_Size) {
    final obj_Path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & Obj_Size);
    if (Hole != null) {
      if (Oval) {
        obj_Path.addOval(Hole!);
      } else {
        obj_Path.addRRect(
          RRect.fromRectAndRadius(Hole!, const Radius.circular(12)),
        );
      }
    }
    Obj_Canvas.drawPath(
      obj_Path,
      Paint()..color = BackgroundColor ?? Colors.black.withValues(alpha: .72),
    );
    if (Hole != null) {
      final obj_Paint = Paint()
        ..color = ColorValue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      if (Oval) {
        Obj_Canvas.drawOval(Hole!, obj_Paint);
      } else {
        Obj_Canvas.drawRRect(
          RRect.fromRectAndRadius(Hole!, const Radius.circular(12)),
          obj_Paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant AppSpotlightPainter Old) =>
      Old.Hole != Hole ||
      Old.Oval != Oval ||
      Old.ColorValue != ColorValue ||
      Old.BackgroundColor != BackgroundColor;
}
