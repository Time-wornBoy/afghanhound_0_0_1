// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../common/app_language.dart';

/// Requests an ad only while entering history, never from the camera screen.
class AttendanceAdGate extends StatefulWidget {
  const AttendanceAdGate({
    super.key,
    required this.Child,
    this.ValidatePlatform = ValidateAndroid,
  });
  final Widget Child;
  final bool Function() ValidatePlatform;

  static bool ValidateAndroid() => !kIsWeb && Platform.isAndroid;

  static String GetAdUnitID({bool Bool_Release = kReleaseMode}) => Bool_Release
      ? 'ca-app-pub-2338508943945024/2052162190'
      : 'ca-app-pub-3940256099942544/1033173712';

  @override
  State<AttendanceAdGate> createState() => _AttendanceAdGateState();
}

class _AttendanceAdGateState extends State<AttendanceAdGate> {
  bool _bool_Opening = true;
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
    if (mounted) setState(() => _bool_Opening = false);
  }

  void SetDeadline() {
    _obj_Timeout?.cancel();
    _obj_Timeout = Timer(const Duration(seconds: 4), SetFinish);
  }

  void SetStart() {
    if (!mounted) return;
    if (!widget.ValidatePlatform()) {
      SetFinish();
      return;
    }
    SetDeadline();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => SetConsent(),
        (_) => SetLoad(),
      );
    } catch (_) {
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
      if (!await ConsentInformation.instance.canRequestAds() ||
          !ValidateActive()) {
        SetFinish();
        return;
      }
      await MobileAds.instance.initialize();
      if (!ValidateActive()) return;
      await InterstitialAd.load(
        adUnitId: AttendanceAdGate.GetAdUnitID(),
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (obj_Ad) {
            if (!ValidateActive()) {
              obj_Ad.dispose();
              SetFinish();
              return;
            }
            _obj_Timeout?.cancel();
            _obj_Ad = obj_Ad;
            obj_Ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (_) => SetDisposeAd(),
              onAdFailedToShowFullScreenContent: (_, obj_Error) =>
                  SetDisposeAd(),
            );
            obj_Ad.show().catchError((Object obj_Error) => SetDisposeAd());
          },
          onAdFailedToLoad: (_) => SetFinish(),
        ),
      );
    } catch (_) {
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
    if (_bool_Opening) {
      return Scaffold(
        appBar: AppBar(title: const AppText('message.attendance_history')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      children: [
        Expanded(child: widget.Child),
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
