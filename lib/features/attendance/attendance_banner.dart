// ignore_for_file: non_constant_identifier_names
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Bottom banner for the face-recognition attendance screen.
class AttendanceBanner extends StatefulWidget {
  const AttendanceBanner({super.key});

  @override
  State<AttendanceBanner> createState() => _AttendanceBannerState();
}

class _AttendanceBannerState extends State<AttendanceBanner> {
  BannerAd? _obj_Ad;
  bool _bool_Loaded = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb || !Platform.isAndroid) return;
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => SetConsent(),
      (obj_Error) {
        debugPrint(
          '[AttendanceAds] Banner consent update failed: ${obj_Error.message}',
        );
        SetLoad();
      },
    );
  }

  Future<void> SetConsent() async {
    try {
      final obj_Status = await ConsentInformation.instance.getConsentStatus();
      if (!mounted) return;
      if (obj_Status != ConsentStatus.required) {
        await SetLoad();
        return;
      }
      ConsentForm.loadConsentForm((obj_Form) {
        if (!mounted ||
            ModalRoute.of(context)?.isCurrent != true ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          obj_Form.dispose();
          return;
        }
        obj_Form.show((_) {
          obj_Form.dispose();
          SetLoad();
        });
      }, (_) => SetLoad());
    } catch (obj_Error) {
      debugPrint('[AttendanceAds] Banner consent failed: $obj_Error');
    }
  }

  Future<void> SetLoad() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds() || !mounted) {
        return;
      }
      await MobileAds.instance.initialize();
      if (!mounted) return;
      final obj_Ad = BannerAd(
        adUnitId: kReleaseMode
            ? 'ca-app-pub-2338508943945024/8262347325'
            : 'ca-app-pub-3940256099942544/6300978111',
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (obj_Ad) {
            if (!mounted) return;
            setState(() => _bool_Loaded = true);
            debugPrint('[AttendanceAds] Banner loaded.');
          },
          onAdFailedToLoad: (obj_Ad, obj_Error) {
            debugPrint('[AttendanceAds] Banner failed: $obj_Error');
            obj_Ad.dispose();
            if (identical(_obj_Ad, obj_Ad)) _obj_Ad = null;
          },
        ),
      );
      _obj_Ad = obj_Ad;
      await obj_Ad.load();
    } catch (obj_Error) {
      debugPrint('[AttendanceAds] Banner exception: $obj_Error');
      _obj_Ad?.dispose();
      _obj_Ad = null;
    }
  }

  @override
  void dispose() {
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
