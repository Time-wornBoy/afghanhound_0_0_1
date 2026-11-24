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
  _AdminFilePicker? _obj_FilePicker;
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
    _obj_FilePicker = null;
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
      _obj_FilePicker = null;
      _bool_Verified = false;
    }
    // A route can enter/leave during the navigator's build phase.
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  /// Preserve an existing session only for the picker opened by this route.
  /// The original five-minute deadline continues while the picker is open.
  Future<T> RunFilePicker<T>(
    BuildContext Obj_Context,
    Future<T> Function() func_Picker,
  ) async {
    final obj_Route = ModalRoute.of(Obj_Context);
    if (!IsVerified ||
        obj_Route?.isCurrent != true ||
        _obj_FilePicker != null) {
      return func_Picker();
    }
    final obj_Picker = _AdminFilePicker(
      () => Obj_Context.mounted && obj_Route!.isCurrent,
    );
    _obj_FilePicker = obj_Picker;
    try {
      return await func_Picker();
    } finally {
      obj_Picker.Completed = true;
      if (identical(_obj_FilePicker, obj_Picker)) {
        if (!obj_Picker.ValidateOwner()) {
          _int_Epoch++;
          SetLocked();
        } else if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          _obj_FilePicker = null;
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    final obj_Picker = _obj_FilePicker;
    if (obj_Picker != null) {
      if (IsVerified &&
          obj_Picker.ValidateOwner() &&
          Obj_State != AppLifecycleState.detached) {
        if (Obj_State == AppLifecycleState.resumed) {
          // Returning consumes the exception even if the native result arrives later.
          if (obj_Picker.Departed || obj_Picker.Completed) {
            _obj_FilePicker = null;
          }
        } else {
          obj_Picker.Departed = true;
        }
        return;
      }
      _int_Epoch++;
      SetLocked();
      return;
    }
    if (Obj_State != AppLifecycleState.resumed) {
      _int_Epoch++;
      SetLocked();
    }
  }
}

class _AdminFilePicker {
  _AdminFilePicker(this.ValidateOwner);
  final bool Function() ValidateOwner;
  bool Departed = false;
  bool Completed = false;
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
