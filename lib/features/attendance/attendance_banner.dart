// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Bottom banner for the face-recognition attendance screen.
class AttendanceBanner extends StatefulWidget {
  const AttendanceBanner({super.key, this.ValidatePlatform = ValidateAndroid});

  final bool Function() ValidatePlatform;

  static bool ValidateAndroid() => !kIsWeb && Platform.isAndroid;

  @override
  State<AttendanceBanner> createState() => _AttendanceBannerState();
}

class _AttendanceBannerState extends State<AttendanceBanner>
    with WidgetsBindingObserver {
  BannerAd? _obj_Ad;
  Timer? _obj_Retry;
  bool _bool_Loaded = false;
  bool _bool_Preparing = false;
  int _int_RetrySeconds = 30;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => SetStart());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    if (Obj_State == AppLifecycleState.resumed) {
      SetStart();
    } else {
      _obj_Retry?.cancel();
      _obj_Retry = null;
    }
  }

  bool ValidateActive() =>
      mounted &&
      widget.ValidatePlatform() &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void SetStart() {
    if (!ValidateActive() ||
        _bool_Preparing ||
        _obj_Ad != null ||
        _obj_Retry != null) {
      return;
    }
    _bool_Preparing = true;
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => SetConsent(),
        (obj_Error) {
          debugPrint(
            '[AttendanceAds] Banner consent update failed: ${obj_Error.message}',
          );
          SetLoad(Bool_RetryIfUnavailable: true);
        },
      );
    } catch (obj_Error) {
      debugPrint('[AttendanceAds] Banner consent update exception: $obj_Error');
      SetRetry();
    }
  }

  void SetRetry() {
    _bool_Preparing = false;
    if (!ValidateActive() || _obj_Retry != null) return;
    // Retry failed requests only. Successful banners use AdMob's refresh policy.
    _obj_Retry = Timer(Duration(seconds: _int_RetrySeconds), () {
      _obj_Retry = null;
      SetStart();
    });
    _int_RetrySeconds = (_int_RetrySeconds * 2).clamp(30, 120);
  }

  Future<void> SetConsent() async {
    try {
      final obj_Status = await ConsentInformation.instance.getConsentStatus();
      if (!ValidateActive()) {
        _bool_Preparing = false;
        return;
      }
      if (obj_Status != ConsentStatus.required) {
        await SetLoad();
        return;
      }
      ConsentForm.loadConsentForm((obj_Form) {
        if (!ValidateActive()) {
          obj_Form.dispose();
          _bool_Preparing = false;
          return;
        }
        obj_Form.show((obj_Error) {
          obj_Form.dispose();
          SetLoad(Bool_RetryIfUnavailable: obj_Error != null);
        });
      }, (_) => SetLoad(Bool_RetryIfUnavailable: true));
    } catch (obj_Error) {
      debugPrint('[AttendanceAds] Banner consent failed: $obj_Error');
      SetRetry();
    }
  }

  Future<void> SetLoad({bool Bool_RetryIfUnavailable = false}) async {
    try {
      final bool bool_Allowed = await ConsentInformation.instance
          .canRequestAds();
      if (!bool_Allowed || !ValidateActive()) {
        _bool_Preparing = false;
        if (Bool_RetryIfUnavailable) SetRetry();
        return;
      }
      await MobileAds.instance.initialize();
      if (!ValidateActive()) {
        _bool_Preparing = false;
        return;
      }
      final obj_Ad = BannerAd(
        adUnitId: kReleaseMode
            ? 'ca-app-pub-2338508943945024/8262347325'
            : 'ca-app-pub-3940256099942544/6300978111',
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (obj_Ad) {
            if (!mounted || !identical(_obj_Ad, obj_Ad)) {
              obj_Ad.dispose();
              return;
            }
            _bool_Preparing = false;
            _int_RetrySeconds = 30;
            setState(() => _bool_Loaded = true);
            debugPrint('[AttendanceAds] Banner loaded.');
          },
          onAdFailedToLoad: (obj_Ad, obj_Error) {
            debugPrint('[AttendanceAds] Banner failed: $obj_Error');
            obj_Ad.dispose();
            if (!mounted || !identical(_obj_Ad, obj_Ad)) return;
            setState(() {
              _obj_Ad = null;
              _bool_Loaded = false;
            });
            SetRetry();
          },
        ),
      );
      _obj_Ad = obj_Ad;
      await obj_Ad.load();
    } catch (obj_Error) {
      debugPrint('[AttendanceAds] Banner exception: $obj_Error');
      _obj_Ad?.dispose();
      _obj_Ad = null;
      SetRetry();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _obj_Retry?.cancel();
    _obj_Ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final obj_Ad = _obj_Ad;
    if (!_bool_Loaded || obj_Ad == null) return const SizedBox.shrink();
    return Material(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: obj_Ad.size.width.toDouble(),
              height: obj_Ad.size.height.toDouble(),
              child: AdWidget(ad: obj_Ad),
            ),
          ),
        ),
      ),
    );
  }
}
