// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../common/app_language.dart';

import 'face_confirmation.dart';

class FaceConfirmationOverlay extends StatelessWidget {
  const FaceConfirmationOverlay({
    super.key,
    required this.Confirmation,
    required this.IsSaving,
    required this.OnConfirm,
  });
  final FaceConfirmation Confirmation;
  final bool IsSaving;
  final ValueChanged<bool> OnConfirm;

  @override
  Widget build(BuildContext Obj_Context) => FutureBuilder<Uint8List>(
    future: Confirmation.Snapshot,
    builder: (obj_Context, obj_Snapshot) {
      final str_Error = obj_Snapshot.hasError
          ? '확인 영상을 만들지 못했습니다. 다시 인식해 주세요.'
          : Confirmation.ValidationMessage;
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (obj_Snapshot.hasData)
            Image.memory(
              obj_Snapshot.data!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          const ColoredBox(color: Color(0x55000000)),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  color: Theme.of(Obj_Context).colorScheme.surface
                      .withValues(alpha: 0.94),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          'message.are_you',
                          Parameters: {'name': Confirmation.Profile.Name},
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(Obj_Context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (str_Error != null)
                          AppText(
                            str_Error,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(Obj_Context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        if (!obj_Snapshot.hasData && !obj_Snapshot.hasError ||
                            IsSaving)
                          const Padding(
                            padding: EdgeInsets.all(8),
                            child: LinearProgressIndicator(),
                          ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            TextButton(
                              onPressed: IsSaving
                                  ? null
                                  : () => OnConfirm(false),
                              child: AppText(
                                str_Error == null ? '아닙니다' : '다시 인식',
                              ),
                            ),
                            if (str_Error == null)
                              FilledButton(
                                onPressed: IsSaving || !obj_Snapshot.hasData
                                    ? null
                                    : () => OnConfirm(true),
                                child: const AppText('message.yes'),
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
        ],
      );
    },
  );
}
