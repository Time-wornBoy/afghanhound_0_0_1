// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../common/app_language.dart';
import '../../common/admin_session.dart';
import 'attendance_ad_log.dart';

/// Every records entry retries an unavailable ad once before allowing PIN access.
class AttendanceAdGate extends StatefulWidget {
  const AttendanceAdGate({
    super.key,
    required this.Child,
    this.Title = 'message.attendance_history',
    this.ValidatePlatform = ValidateAndroid,
    this.ValidateAccess,
    this.LoadAd = LoadInterstitial,
    this.WriteLog,
  });
  final Widget Child;
  final String Title;
  final bool Function() ValidatePlatform;
  final Future<bool> Function(BuildContext)? ValidateAccess;
  final Future<void> Function(InterstitialAdLoadCallback) LoadAd;
  final Future<void> Function(Map<String, Object?>)? WriteLog;
  static const int MaxAttempts = 2;

  static Future<void> LoadInterstitial(
    InterstitialAdLoadCallback Obj_Callback,
  ) async {
    await MobileAds.instance.initialize();
    await InterstitialAd.load(
      adUnitId: GetAdUnitID(),
      request: const AdRequest(),
      adLoadCallback: Obj_Callback,
    );
  }

  static Future<bool> ShowNotice(BuildContext Obj_Context) async =>
      await showDialog<bool>(
        context: Obj_Context,
        barrierDismissible: false,
        builder: (obj_Context) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const AppText('ads.notice_title'),
            content: const AppText('ads.notice_body'),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(obj_Context, true),
                child: const AppText('ads.watch'),
              ),
            ],
          ),
        ),
      ) ??
      false;

  static bool ValidateAndroid() => !kIsWeb && Platform.isAndroid;

  static String GetAdUnitID({bool Bool_Release = kReleaseMode}) => Bool_Release
      ? 'ca-app-pub-2338508943945024/2052162190'
      : 'ca-app-pub-3940256099942544/1033173712';

  @override
  State<AttendanceAdGate> createState() => _AttendanceAdGateState();
}

class _AttendanceAdGateState extends State<AttendanceAdGate>
    with WidgetsBindingObserver {
  bool _bool_Opening = true;
  bool _bool_Verifying = false;
  bool _bool_AccessStarted = false;
  bool _bool_PrivacyRequired = false;
  bool _bool_Loading = false;
  bool _bool_Displayed = false;
  bool _bool_RetryPending = false;
  int _int_Attempt = 0;
  late final String _str_EntryID =
      '${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';
  Timer? _obj_Timeout;
  InterstitialAd? _obj_Ad;

  bool ValidatePending(int Int_Attempt) =>
      mounted && _bool_Opening && _bool_Loading && Int_Attempt == _int_Attempt;

  bool ValidateActive(int Int_Attempt) =>
      ValidatePending(Int_Attempt) &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => SetStart());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    if (Obj_State == AppLifecycleState.resumed) {
      if (_bool_Verifying) {
        WidgetsBinding.instance.addPostFrameCallback((_) => ShowAccess());
      } else if (_bool_RetryPending) {
        WidgetsBinding.instance.addPostFrameCallback((_) => SetRetry());
      }
    }
  }

  void SetFinish() {
    _obj_Timeout?.cancel();
    if (!mounted || !_bool_Opening) return;
    setState(() {
      _bool_Loading = false;
      _bool_RetryPending = false;
      _bool_Opening = false;
      _bool_Verifying = widget.ValidateAccess != null;
    });
    if (_bool_Verifying) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ShowAccess());
    }
  }

  Future<void> ShowAccess() async {
    if (!mounted ||
        !_bool_Verifying ||
        _bool_AccessStarted ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _bool_AccessStarted = true;
    bool bool_Verified = false;
    try {
      bool_Verified = await widget.ValidateAccess!(context);
    } catch (obj_Error) {
      SetLog(
        'Access verification failed: ${obj_Error.runtimeType}.',
        Stage: 'access',
      );
    }
    if (!mounted) return;
    if (!bool_Verified) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _bool_Verifying = false);
  }

  void SetLog(
    String Str_Message, {
    String Stage = 'flow',
    int? Attempt,
    Object? Error,
    String? Action,
  }) {
    String GetText(String Str_Value) =>
        Str_Value.length > 2048 ? Str_Value.substring(0, 2048) : Str_Value;
    final dic_Entry = <String, Object?>{
      'timestampUTC': DateTime.now().toUtc().toIso8601String(),
      'entryID': _str_EntryID,
      'screen': widget.Title,
      'attempt': Attempt ?? _int_Attempt,
      'maxAttempts': AttendanceAdGate.MaxAttempts,
      'stage': Stage,
      'message': GetText(Str_Message),
      'testAds': !kReleaseMode,
      'action': ?Action,
      if (Error is AdError) ...{
        'domain': GetText(Error.domain),
        'code': Error.code,
        'errorMessage': GetText(Error.message),
      } else if (Error is FormError) ...{
        'code': Error.errorCode,
        'errorMessage': GetText(Error.message),
      } else if (Error != null) ...{
        'errorType': Error.runtimeType.toString(),
        'errorMessage': GetText(Error.toString()),
      },
      if (Error is LoadAdError && Error.responseInfo != null) ...{
        'responseID': Error.responseInfo!.responseId,
        'adapter': Error.responseInfo!.mediationAdapterClassName,
      },
    };
    unawaited(
      Future<void>.sync(
        () => (widget.WriteLog ?? AttendanceAdLog.Instance.SetEntry)(dic_Entry),
      ).catchError((Object obj_Error) {
        debugPrint(
          '[AttendanceAds] Log write failed: ${obj_Error.runtimeType}',
        );
      }),
    );
  }

  void SetFailure(
    int Int_Attempt, {
    required String Stage,
    Object? Error,
    String Message = 'Ad attempt failed.',
  }) {
    if (!ValidatePending(Int_Attempt)) return;
    _obj_Timeout?.cancel();
    _obj_Ad?.dispose();
    _obj_Ad = null;
    final bool bool_Retry = Int_Attempt < AttendanceAdGate.MaxAttempts;
    SetLog(
      Message,
      Stage: Stage,
      Attempt: Int_Attempt,
      Error: Error,
      Action: bool_Retry ? 'retry' : 'continue_to_access',
    );
    setState(() {
      _bool_Loading = false;
      _bool_RetryPending = bool_Retry;
    });
    if (bool_Retry) {
      SetRetry();
    } else {
      SetFinish();
    }
  }

  void SetRetry() {
    if (!mounted ||
        !_bool_RetryPending ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    SetStart();
  }

  void SetDeadline(int Int_Attempt) {
    _obj_Timeout?.cancel();
    _obj_Timeout = Timer(const Duration(seconds: 15), () {
      SetFailure(
        Int_Attempt,
        Stage: 'timeout',
        Message: 'Ad preparation exceeded 15 seconds.',
      );
    });
  }

  void SetStart() {
    if (!mounted || !_bool_Opening || _bool_Loading) return;
    final int int_Attempt = ++_int_Attempt;
    setState(() {
      _bool_Loading = true;
      _bool_RetryPending = false;
      _bool_Displayed = false;
    });
    if (!widget.ValidatePlatform()) {
      SetFinish();
      return;
    }
    SetDeadline(int_Attempt);
    SetLog('Starting consent update.', Stage: 'consent_update');
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => SetConsent(int_Attempt),
        (obj_Error) {
          if (!ValidatePending(int_Attempt)) return;
          SetLog(
            'Consent update failed; checking existing consent.',
            Stage: 'consent_update',
            Attempt: int_Attempt,
            Error: obj_Error,
          );
          SetLoad(int_Attempt);
        },
      );
    } catch (obj_Error) {
      SetFailure(int_Attempt, Stage: 'consent_update', Error: obj_Error);
    }
  }

  Future<void> SetConsent(int Int_Attempt) async {
    try {
      if (!ValidatePending(Int_Attempt)) return;
      final obj_Status = await ConsentInformation.instance.getConsentStatus();
      if (!ValidateActive(Int_Attempt)) {
        SetFailure(Int_Attempt, Stage: 'inactive');
        return;
      }
      if (obj_Status != ConsentStatus.required) {
        await SetLoad(Int_Attempt);
        return;
      }
      ConsentForm.loadConsentForm(
        (obj_Form) {
          if (!ValidateActive(Int_Attempt)) {
            obj_Form.dispose();
            SetFailure(Int_Attempt, Stage: 'inactive');
            return;
          }
          _obj_Timeout?.cancel();
          obj_Form.show((obj_Error) {
            obj_Form.dispose();
            if (!ValidatePending(Int_Attempt)) return;
            if (obj_Error != null) {
              SetLog(
                'Consent form display failed.',
                Stage: 'consent_form_show',
                Attempt: Int_Attempt,
                Error: obj_Error,
              );
            }
            if (!ValidateActive(Int_Attempt)) {
              SetFailure(Int_Attempt, Stage: 'inactive');
              return;
            }
            SetDeadline(Int_Attempt);
            SetLoad(Int_Attempt);
          });
        },
        (obj_Error) {
          if (!ValidatePending(Int_Attempt)) return;
          SetLog(
            'Consent form load failed.',
            Stage: 'consent_form_load',
            Attempt: Int_Attempt,
            Error: obj_Error,
          );
          SetLoad(Int_Attempt);
        },
      );
    } catch (obj_Error) {
      SetFailure(Int_Attempt, Stage: 'consent', Error: obj_Error);
    }
  }

  Future<void> SetLoad(int Int_Attempt) async {
    try {
      if (!ValidatePending(Int_Attempt)) return;
      final obj_Privacy = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      if (ValidatePending(Int_Attempt)) {
        setState(
          () => _bool_PrivacyRequired =
              obj_Privacy == PrivacyOptionsRequirementStatus.required,
        );
      }
      final bool_CanRequest = await ConsentInformation.instance.canRequestAds();
      if (!ValidatePending(Int_Attempt)) return;
      SetLog(
        'Consent permits ads: $bool_CanRequest; entry active: ${ValidateActive(Int_Attempt)}',
      );
      if (!bool_CanRequest || !ValidateActive(Int_Attempt)) {
        SetFailure(
          Int_Attempt,
          Stage: bool_CanRequest ? 'inactive' : 'consent_unavailable',
        );
        return;
      }
      SetLog('Loading interstitial.');
      await widget.LoadAd(
        InterstitialAdLoadCallback(
          onAdLoaded: (obj_Ad) async {
            if (!ValidateActive(Int_Attempt)) {
              obj_Ad.dispose();
              SetFailure(Int_Attempt, Stage: 'inactive');
              return;
            }
            SetLog('Interstitial loaded.', Stage: 'load', Attempt: Int_Attempt);
            _obj_Timeout?.cancel();
            _obj_Ad = obj_Ad;
            obj_Ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdShowedFullScreenContent: (_) {
                if (!ValidatePending(Int_Attempt)) return;
                _bool_Displayed = true;
                _obj_Timeout?.cancel();
                SetLog('Interstitial displayed.');
              },
              onAdDismissedFullScreenContent: (_) => SetDisposeAd(Int_Attempt),
              onAdFailedToShowFullScreenContent: (_, obj_Error) {
                SetFailure(Int_Attempt, Stage: 'display', Error: obj_Error);
              },
            );
            try {
              final bool_Watch = await AttendanceAdGate.ShowNotice(context);
              if (!bool_Watch || !ValidateActive(Int_Attempt)) {
                SetFailure(Int_Attempt, Stage: 'inactive');
                return;
              }
              SetDeadline(Int_Attempt);
              await obj_Ad.show();
            } catch (obj_Error) {
              SetFailure(Int_Attempt, Stage: 'display', Error: obj_Error);
            }
          },
          onAdFailedToLoad: (obj_Error) {
            SetFailure(Int_Attempt, Stage: 'load', Error: obj_Error);
          },
        ),
      );
    } catch (obj_Error) {
      SetFailure(Int_Attempt, Stage: 'initialize_or_load', Error: obj_Error);
    }
  }

  void SetDisposeAd(int Int_Attempt) {
    if (!ValidatePending(Int_Attempt)) return;
    if (!_bool_Displayed) {
      SetFailure(
        Int_Attempt,
        Stage: 'display',
        Message: 'Ad closed before display confirmation.',
      );
      return;
    }
    _obj_Ad?.dispose();
    _obj_Ad = null;
    SetFinish();
  }

  Future<void> ShowPrivacy() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((obj_Error) {
        if (obj_Error != null) {
          SetLog('Privacy options failed.', Stage: 'privacy', Error: obj_Error);
        }
      });
    } catch (obj_Error) {
      SetLog('Privacy options failed.', Stage: 'privacy', Error: obj_Error);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _obj_Timeout?.cancel();
    _obj_Ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext Obj_Context) {
    if (_bool_Opening || _bool_Verifying) {
      return Scaffold(
        appBar: AppBar(title: AppText(widget.Title)),
        body: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                if (_bool_Opening)
                  AppText(
                    _int_Attempt > 1 || _bool_RetryPending
                        ? 'ads.reloading'
                        : 'ads.loading',
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: widget.ValidateAccess == null
              ? widget.Child
              : AdminArea(Child: widget.Child),
        ),
        if (_bool_PrivacyRequired)
          Material(
            child: SafeArea(
              top: false,
              child: TextButton(
                onPressed: ShowPrivacy,
                child: const AppText('ads.privacy_options'),
              ),
            ),
          ),
      ],
    );
  }
}
