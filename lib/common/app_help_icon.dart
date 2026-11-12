// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'app_language.dart';

class AppHelpIcon extends StatefulWidget {
  const AppHelpIcon({super.key, required this.Message});
  final String Message;
  @override
  State<AppHelpIcon> createState() => _AppHelpIconState();
}

class _AppHelpIconState extends State<AppHelpIcon> {
  final GlobalKey<TooltipState> _obj_TooltipKey = GlobalKey<TooltipState>();
  @override
  Widget build(BuildContext Obj_Context) => Tooltip(
    key: _obj_TooltipKey,
    message: AppLanguage.GetText(widget.Message),
    constraints: BoxConstraints(
      maxWidth:
          MediaQuery.sizeOf(Obj_Context).width.clamp(80.0, 340.0).toDouble() -
          32,
    ),
    showDuration: const Duration(seconds: 10),
    triggerMode: TooltipTriggerMode.manual,
    child: IconButton(
      icon: const Icon(Icons.info_outline, size: 21),
      onPressed: () => _obj_TooltipKey.currentState?.ensureTooltipVisible(),
    ),
  );
}
