// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../common/app_language.dart';
import '../../common/admin_session.dart';

/// Every entry into attendance/monthly records waits for a displayed ad to close.
class AttendanceAdGate extends StatefulWidget {
  const AttendanceAdGate({
    super.key,
    required this.Child,
    this.Title = 'message.attendance_history',
    this.ValidatePlatform = ValidateAndroid,
    this.ValidateAccess,
    this.LoadAd = LoadInterstitial,
  });
  final Widget Child;
  final String Title;
  final bool Function() ValidatePlatform;
  final Future<bool> Function(BuildContext)? ValidateAccess;
  final Future<void> Function(InterstitialAdLoadCallback) LoadAd;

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

class _AttendanceAdGateState extends State<AttendanceAdGate> {
  bool _bool_Opening = true;
  bool _bool_Verifying = false;
  bool _bool_PrivacyRequired = false;
  bool _bool_Loading = false;
  bool _bool_Displayed = false;
  String? _str_Error;
  int _int_Attempt = 0;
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
    WidgetsBinding.instance.addPostFrameCallback((_) => SetStart());
  }

  void SetFinish() {
    _obj_Timeout?.cancel();
    if (!mounted || !_bool_Opening) return;
    setState(() {
      _bool_Loading = false;
      _bool_Opening = false;
      _bool_Verifying = widget.ValidateAccess != null;
    });
    if (_bool_Verifying) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ShowAccess());
    }
  }

  Future<void> ShowAccess() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    bool bool_Verified = false;
    try {
      bool_Verified = await widget.ValidateAccess!(context);
    } catch (obj_Error) {
      SetLog('Access verification failed: $obj_Error');
    }
    if (!mounted) return;
    if (!bool_Verified) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _bool_Verifying = false);
  }

  void SetLog(String Str_Message) {
    debugPrint('[AttendanceAds] $Str_Message');
  }

  void SetFailure(int Int_Attempt) {
    if (!ValidatePending(Int_Attempt)) return;
    _obj_Timeout?.cancel();
    _obj_Ad?.dispose();
    _obj_Ad = null;
    setState(() {
      _bool_Loading = false;
      _bool_Displayed = false;
      _str_Error = 'ads.unavailable';
    });
  }

  void SetDeadline(int Int_Attempt) {
    _obj_Timeout?.cancel();
    _obj_Timeout = Timer(const Duration(seconds: 15), () {
      SetLog('Entry preparation timed out; records remain locked.');
      SetFailure(Int_Attempt);
    });
  }

  void SetStart() {
    if (!mounted || !_bool_Opening || _bool_Loading) return;
    final int int_Attempt = ++_int_Attempt;
    setState(() {
      _bool_Loading = true;
      _bool_Displayed = false;
      _str_Error = null;
    });
    if (!widget.ValidatePlatform()) {
      SetFinish();
      return;
    }
    SetDeadline(int_Attempt);
    SetLog('Starting consent update. Test ads: ${!kReleaseMode}');
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => SetConsent(int_Attempt),
        (obj_Error) {
          SetLog(
            'Consent update failed: ${obj_Error.errorCode}: ${obj_Error.message}',
          );
          if (ValidatePending(int_Attempt)) SetLoad(int_Attempt);
        },
      );
    } catch (obj_Error) {
      SetLog('Consent update exception: $obj_Error');
      SetFailure(int_Attempt);
    }
  }

  Future<void> SetConsent(int Int_Attempt) async {
    try {
      if (!ValidatePending(Int_Attempt)) return;
      final obj_Status = await ConsentInformation.instance.getConsentStatus();
      if (!ValidateActive(Int_Attempt)) {
        SetFailure(Int_Attempt);
        return;
      }
      if (obj_Status != ConsentStatus.required) {
        await SetLoad(Int_Attempt);
        return;
      }
      ConsentForm.loadConsentForm((obj_Form) {
        if (!ValidateActive(Int_Attempt)) {
          obj_Form.dispose();
          SetFailure(Int_Attempt);
          return;
        }
        _obj_Timeout?.cancel();
        obj_Form.show((_) {
          obj_Form.dispose();
          if (!ValidateActive(Int_Attempt)) {
            SetFailure(Int_Attempt);
            return;
          }
          SetDeadline(Int_Attempt);
          SetLoad(Int_Attempt);
        });
      }, (_) => SetLoad(Int_Attempt));
    } catch (_) {
      SetFailure(Int_Attempt);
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
      SetLog(
        'Consent permits ads: $bool_CanRequest; entry active: ${ValidateActive(Int_Attempt)}',
      );
      if (!bool_CanRequest || !ValidateActive(Int_Attempt)) {
        SetFailure(Int_Attempt);
        return;
      }
      SetLog('Loading interstitial.');
      await widget.LoadAd(
        InterstitialAdLoadCallback(
          onAdLoaded: (obj_Ad) async {
            SetLog(
              'Interstitial loaded; entry active: ${ValidateActive(Int_Attempt)}',
            );
            if (!ValidateActive(Int_Attempt)) {
              obj_Ad.dispose();
              SetFailure(Int_Attempt);
              return;
            }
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
                SetLog('Display failed: $obj_Error');
                SetFailure(Int_Attempt);
              },
            );
            try {
              final bool_Watch = await AttendanceAdGate.ShowNotice(context);
              if (!bool_Watch || !ValidateActive(Int_Attempt)) {
                SetFailure(Int_Attempt);
                return;
              }
              SetDeadline(Int_Attempt);
              await obj_Ad.show();
            } catch (_) {
              SetFailure(Int_Attempt);
            }
          },
          onAdFailedToLoad: (obj_Error) {
            SetLog('Load failed: $obj_Error');
            SetFailure(Int_Attempt);
          },
        ),
      );
    } catch (obj_Error) {
      SetLog('Ad initialization/load exception: $obj_Error');
      SetFailure(Int_Attempt);
    }
  }

  void SetDisposeAd(int Int_Attempt) {
    if (!ValidatePending(Int_Attempt)) return;
    if (!_bool_Displayed) {
      SetFailure(Int_Attempt);
      return;
    }
    _obj_Ad?.dispose();
    _obj_Ad = null;
    SetFinish();
  }

  Future<void> ShowPrivacy() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
    } catch (_) {
      // Keep the retry screen; privacy form errors never unlock the records.
    }
  }

  @override
  void dispose() {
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
                if (_str_Error == null) const CircularProgressIndicator(),
                const SizedBox(height: 24),
                if (_str_Error != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: AppText(_str_Error!, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: SetStart,
                    child: const AppText('ads.retry'),
                  ),
                  if (_bool_PrivacyRequired)
                    TextButton(
                      onPressed: ShowPrivacy,
                      child: const AppText('ads.privacy_options'),
                    ),
                ] else if (_bool_Opening)
                  const AppText('ads.loading'),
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
