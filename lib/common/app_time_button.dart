// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'app_language.dart';

class AppTimeButton extends StatelessWidget {
  const AppTimeButton({
    super.key,
    required this.Label,
    required this.Value,
    required this.OnPressed,
  });
  final String Label;
  final String Value;
  final VoidCallback? OnPressed;
  @override
  Widget build(BuildContext Obj_Context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: OutlinedButton(
      onPressed: OnPressed,
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: Theme.of(Obj_Context).colorScheme.primary),
        padding: const EdgeInsets.all(16),
        backgroundColor: Theme.of(Obj_Context).colorScheme.primaryContainer
            .withValues(alpha: .3),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(Label),
                Text(
                  Value,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const AppText(
                  'input.tap_to_change',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );
}
