// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter/material.dart';

import 'app_language.dart';

class AppFilterField extends StatelessWidget {
  const AppFilterField({
    super.key,
    required this.Label,
    required this.Child,
    this.OnTap,
  });
  final String Label;
  final Widget Child;
  final VoidCallback? OnTap;
  static const InputDecoration Decoration = InputDecoration(
    isCollapsed: true,
    filled: false,
    contentPadding: EdgeInsets.zero,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    disabledBorder: InputBorder.none,
  );
  @override
  Widget build(BuildContext Obj_Context) {
    final obj_Theme = Theme.of(Obj_Context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 20 * MediaQuery.textScalerOf(Obj_Context).scale(14) / 14,
          child: Text(
            AppLanguage.GetText(Label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: obj_Theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: obj_Theme.colorScheme.outlineVariant),
          ),
          child: InkWell(
            onTap: OnTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height:
                  56 *
                  (MediaQuery.textScalerOf(Obj_Context).scale(16) / 16).clamp(
                    1.0,
                    3.0,
                  ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(alignment: Alignment.centerLeft, child: Child),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
