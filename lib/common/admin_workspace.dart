// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'app_language.dart';
import '../features/attendance/attendance_page.dart';
import '../features/attendance/attendance_monthly_page.dart';
import '../features/attendance/attendance_store.dart';
import '../features/attendance/attendance_ad_gate.dart';
import '../features/settings/settings_page.dart';
import '../features/face_recognition/face_recognition_service.dart';

class AdminWorkspace extends StatefulWidget {
  const AdminWorkspace({
    super.key,
    required this.Store,
    required this.Service,
    this.Initial = 'history',
    this.InitialAdCompleted = false,
    this.ValidateAdPlatform = AttendanceAdGate.ValidateAndroid,
  });
  final AttendanceStore Store;
  final FaceRecognitionService Service;
  final String Initial;
  // The enclosing camera-entry gate has already shown the initial entry's ad.
  final bool InitialAdCompleted;
  final bool Function() ValidateAdPlatform;
  @override
  State<AdminWorkspace> createState() => _AdminWorkspaceState();
}

class _AdminWorkspaceState extends State<AdminWorkspace> {
  late String _str_Page = widget.Initial;
  int _int_Entry = 0;
  void SetPage(String Str_Page) {
    if (Str_Page == _str_Page) return;
    if (Str_Page == 'camera') {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _str_Page = Str_Page;
      _int_Entry++;
    });
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final obj_Menu = PopupMenuButton<String>(
      tooltip: AppLanguage.GetText('menu.navigate'),
      icon: const Icon(Icons.menu),
      onSelected: SetPage,
      itemBuilder: (_) => [
        for (final obj_Entry in const {
          'history': 'message.attendance_history',
          'monthly': 'settings.monthly',
          'settings': 'settings.title',
          'camera': 'message.attendance_check_2',
        }.entries)
          PopupMenuItem(
            value: obj_Entry.key,
            enabled: obj_Entry.key != _str_Page,
            child: AppText(obj_Entry.value),
          ),
      ],
    );
    final obj_Page = switch (_str_Page) {
      'monthly' => AttendanceMonthlyPage(
        Store: widget.Store,
        Navigation: obj_Menu,
      ),
      'settings' => SettingsPage(Service: widget.Service, Navigation: obj_Menu),
      _ => AttendancePage(Store: widget.Store, Navigation: obj_Menu),
    };
    if (_str_Page == 'settings' ||
        (_int_Entry == 0 && widget.InitialAdCompleted)) {
      return obj_Page;
    }
    return AttendanceAdGate(
      key: ValueKey(_int_Entry),
      Title: _str_Page == 'monthly'
          ? 'settings.monthly'
          : 'message.attendance_history',
      ValidatePlatform: widget.ValidateAdPlatform,
      Child: obj_Page,
    );
  }
}
