// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../common/app_language.dart';
import '../../common/admin_session.dart';

/// Requests an ad only while entering history, never from the camera screen.
class AttendanceAdGate extends StatefulWidget {
  const AttendanceAdGate({
    super.key,
    required this.Child,
    this.Title = 'message.attendance_history',
    this.ValidatePlatform = ValidateAndroid,
    this.ValidateAccess,
  });
  final Widget Child;
  final String Title;
  final bool Function() ValidatePlatform;
  final Future<bool> Function(BuildContext)? ValidateAccess;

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
  Timer? _obj_Timeout;
  InterstitialAd? _obj_Ad;

  bool ValidateActive() =>
      mounted &&
      _bool_Opening &&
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

  void SetDeadline() {
    _obj_Timeout?.cancel();
    _obj_Timeout = Timer(const Duration(seconds: 15), () {
      SetLog('Entry preparation timed out; continuing to history.');
      SetFinish();
    });
  }

  void SetStart() {
    if (!mounted) return;
    if (!widget.ValidatePlatform()) {
      SetFinish();
      return;
    }
    SetDeadline();
    SetLog('Starting consent update. Test ads: ${!kReleaseMode}');
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => SetConsent(),
        (obj_Error) {
          SetLog(
            'Consent update failed: ${obj_Error.errorCode}: ${obj_Error.message}',
          );
          SetLoad();
        },
      );
    } catch (obj_Error) {
      SetLog('Consent update exception: $obj_Error');
      SetFinish();
    }
  }

  Future<void> SetConsent() async {
    try {
      final obj_Status = await ConsentInformation.instance.getConsentStatus();
      if (!ValidateActive()) return;
      if (obj_Status != ConsentStatus.required) {
        await SetLoad();
        return;
      }
      ConsentForm.loadConsentForm((obj_Form) {
        if (!ValidateActive()) {
          obj_Form.dispose();
          return;
        }
        _obj_Timeout?.cancel();
        obj_Form.show((_) {
          obj_Form.dispose();
          if (!ValidateActive()) {
            SetFinish();
            return;
          }
          SetDeadline();
          SetLoad();
        });
      }, (_) => SetLoad());
    } catch (_) {
      SetFinish();
    }
  }

  Future<void> SetLoad() async {
    try {
      final obj_Privacy = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      if (mounted) {
        setState(
          () => _bool_PrivacyRequired =
              obj_Privacy == PrivacyOptionsRequirementStatus.required,
        );
      }
      final bool_CanRequest = await ConsentInformation.instance.canRequestAds();
      SetLog(
        'Consent permits ads: $bool_CanRequest; entry active: ${ValidateActive()}',
      );
      if (!bool_CanRequest || !ValidateActive()) {
        SetFinish();
        return;
      }
      await MobileAds.instance.initialize();
      if (!ValidateActive()) return;
      SetLog('Loading interstitial.');
      await InterstitialAd.load(
        adUnitId: AttendanceAdGate.GetAdUnitID(),
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (obj_Ad) async {
            SetLog('Interstitial loaded; entry active: ${ValidateActive()}');
            if (!ValidateActive()) {
              obj_Ad.dispose();
              SetFinish();
              return;
            }
            _obj_Timeout?.cancel();
            _obj_Ad = obj_Ad;
            obj_Ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdShowedFullScreenContent: (_) =>
                  SetLog('Interstitial displayed.'),
              onAdDismissedFullScreenContent: (_) => SetDisposeAd(),
              onAdFailedToShowFullScreenContent: (_, obj_Error) {
                SetLog('Display failed: $obj_Error');
                SetDisposeAd();
              },
            );
            final bool_Watch = await AttendanceAdGate.ShowNotice(context);
            if (!bool_Watch || !ValidateActive()) {
              SetDisposeAd();
              return;
            }
            obj_Ad.show().catchError((Object obj_Error) => SetDisposeAd());
          },
          onAdFailedToLoad: (obj_Error) {
            SetLog('Load failed: $obj_Error');
            SetFinish();
          },
        ),
      );
    } catch (obj_Error) {
      SetLog('Ad initialization/load exception: $obj_Error');
      SetDisposeAd();
    }
  }

  void SetDisposeAd() {
    _obj_Ad?.dispose();
    _obj_Ad = null;
    SetFinish();
  }

  Future<void> ShowPrivacy() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
    } catch (_) {
      // Consent SDK errors must not prevent viewing attendance records.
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 24),
              if (_bool_Opening) const AppText('ads.loading'),
            ],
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
