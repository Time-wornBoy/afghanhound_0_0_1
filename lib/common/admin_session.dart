// ignore_for_file: non_constant_identifier_names, constant_identifier_names, avoid_renaming_method_parameters
import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_pin.dart';

class AdminSession extends ChangeNotifier with WidgetsBindingObserver {
  AdminSession() {
    WidgetsBinding.instance.addObserver(this);
  }
  static final AdminSession Instance = AdminSession();
  static const Duration Timeout = Duration(minutes: 5);
  Timer? _obj_Timer;
  bool _bool_Verified = false;
  int _int_Areas = 0;
  int _int_Epoch = 0;
  int get Epoch => _int_Epoch;
  bool get IsLocked => _int_Areas > 0 && !_bool_Verified;
  bool get IsVerified => _int_Areas > 0 && _bool_Verified;

  void SetVerified() {
    _bool_Verified = true;
    _obj_Timer?.cancel();
    if (_int_Areas > 0) _obj_Timer = Timer(Timeout, SetLocked);
    notifyListeners();
  }

  void SetLocked() {
    _obj_Timer?.cancel();
    _bool_Verified = false;
    notifyListeners();
  }

  void SetArea(bool Bool_Entering) {
    _int_Areas += Bool_Entering ? 1 : -1;
    if (Bool_Entering && _int_Areas == 1 && _bool_Verified) {
      _obj_Timer = Timer(Timeout, SetLocked);
    }
    if (_int_Areas == 0) {
      _obj_Timer?.cancel();
      _bool_Verified = false;
    }
    // A route can enter/leave during the navigator's build phase.
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    if (Obj_State != AppLifecycleState.resumed) {
      _int_Epoch++;
      SetLocked();
    }
  }
}

/// Covers the root navigator, including dialogs and child routes.
class AdminSessionShield extends StatelessWidget {
  const AdminSessionShield({super.key, required this.Child});
  final Widget Child;
  static final obj_NavigatorKey = GlobalKey<NavigatorState>();
  @override
  Widget build(BuildContext Obj_Context) => ListenableBuilder(
    listenable: AdminSession.Instance,
    builder: (obj_Context, _) => Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: AdminSession.Instance.IsLocked,
          child: Offstage(
            offstage: AdminSession.Instance.IsLocked,
            child: Child,
          ),
        ),
        if (AdminSession.Instance.IsLocked)
          HeroControllerScope.none(
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => AdminPINPage(
                  OnVerified: AdminSession.Instance.SetVerified,
                  OnCancel: () => obj_NavigatorKey.currentState?.popUntil(
                    (obj_Route) => obj_Route.isFirst,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class AdminArea extends StatefulWidget {
  const AdminArea({super.key, required this.Child});
  final Widget Child;
  @override
  State<AdminArea> createState() => _AdminAreaState();
}

class _AdminAreaState extends State<AdminArea> {
  @override
  void initState() {
    super.initState();
    AdminSession.Instance.SetArea(true);
  }

  @override
  void dispose() {
    AdminSession.Instance.SetArea(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext Obj_Context) => widget.Child;
}
