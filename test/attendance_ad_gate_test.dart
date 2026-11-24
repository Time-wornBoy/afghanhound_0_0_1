// ignore_for_file: non_constant_identifier_names
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_ad_gate.dart';

class TestConsentInformation extends ConsentInformation {
  VoidCallback? Callback;
  bool CanRequest = true;
  int int_PrivacyChecks = 0;

  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters Params,
    OnConsentInfoUpdateSuccessListener Success,
    OnConsentInfoUpdateFailureListener Failure,
  ) => Callback = Success;
  @override
  Future<ConsentStatus> getConsentStatus() async => ConsentStatus.notRequired;
  @override
  Future<bool> canRequestAds() async => CanRequest;
  @override
  Future<bool> isConsentFormAvailable() async => false;
  @override
  Future<void> reset() async {}
  @override
  Future<PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async {
    int_PrivacyChecks++;
    return PrivacyOptionsRequirementStatus.notRequired;
  }
}

class TestInterstitialAd implements InterstitialAd {
  @override
  FullScreenContentCallback<InterstitialAd>? fullScreenContentCallback;
  int Shows = 0;
  bool Disposed = false;
  bool FailShow = false;
  @override
  Future<void> show() async {
    Shows++;
    if (FailShow) throw StateError('test display failure');
  }

  @override
  Future<void> dispose() async {
    Disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation Obj_Invocation) =>
      super.noSuchMethod(Obj_Invocation);
}

void main() {
  late ConsentInformation obj_Original;
  late TestConsentInformation obj_Consent;
  InterstitialAdLoadCallback? obj_Callback;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
    obj_Original = ConsentInformation.instance;
    obj_Consent = TestConsentInformation();
    ConsentInformation.instance = obj_Consent;
    obj_Callback = null;
  });
  tearDown(() => ConsentInformation.instance = obj_Original);

  Future<void> SetGate(
    WidgetTester Obj_Tester, {
    String Title = 'message.attendance_history',
    Future<bool> Function(BuildContext)? ValidateAccess,
  }) async {
    Obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendanceAdGate(
          Title: Title,
          ValidatePlatform: () => true,
          ValidateAccess: ValidateAccess,
          LoadAd: (obj_Value) async {
            obj_Callback = obj_Value;
          },
          Child: const Scaffold(body: Text('protected history')),
        ),
      ),
    );
  }

  Future<TestInterstitialAd> ShowAd(
    WidgetTester Obj_Tester, {
    bool Fail = false,
  }) async {
    obj_Consent.Callback!();
    await Obj_Tester.pump();
    final obj_Ad = TestInterstitialAd()..FailShow = Fail;
    obj_Callback!.onAdLoaded(obj_Ad);
    await Obj_Tester.pump();
    await Obj_Tester.pump(const Duration(milliseconds: 300));
    expect(find.text('protected history'), findsNothing);
    await Obj_Tester.tap(find.text(AppLanguage.GetText('ads.watch')));
    await Obj_Tester.pump();
    await Obj_Tester.pump(const Duration(milliseconds: 300));
    return obj_Ad;
  }

  testWidgets(
    'Monthly title and PIN remain gated until displayed ad is closed',
    (obj_Tester) async {
      final obj_Verification = Completer<bool>();
      int int_Verifications = 0;
      await SetGate(
        obj_Tester,
        Title: 'settings.monthly',
        ValidateAccess: (_) {
          int_Verifications++;
          return obj_Verification.future;
        },
      );
      expect(
        find.widgetWithText(AppBar, AppLanguage.GetText('settings.monthly')),
        findsOneWidget,
      );
      final obj_Ad = await ShowAd(obj_Tester);
      expect(obj_Ad.Shows, 1);
      expect(int_Verifications, 0);
      obj_Ad.fullScreenContentCallback!.onAdShowedFullScreenContent!(obj_Ad);
      await obj_Tester.pump(const Duration(seconds: 20));
      expect(int_Verifications, 0);
      expect(find.text('protected history'), findsNothing);
      obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
      await obj_Tester.pump();
      expect(obj_Ad.Disposed, isTrue);
      expect(int_Verifications, 1);
      expect(find.text('protected history'), findsNothing);
      obj_Verification.complete(true);
      await obj_Tester.pumpAndSettle();
      expect(find.text('protected history'), findsOneWidget);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Cancelled PIN returns to camera after ad without exposing history',
    (obj_Tester) async {
      final obj_Navigator = GlobalKey<NavigatorState>();
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await obj_Tester.pumpWidget(
        MaterialApp(
          navigatorKey: obj_Navigator,
          home: const Scaffold(body: Text('camera')),
        ),
      );
      obj_Navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => AttendanceAdGate(
            ValidatePlatform: () => true,
            LoadAd: (obj_Value) async {
              obj_Callback = obj_Value;
            },
            ValidateAccess: (_) async => false,
            Child: const Scaffold(body: Text('protected history')),
          ),
        ),
      );
      await obj_Tester.pump();
      await obj_Tester.pump(const Duration(milliseconds: 350));
      final obj_Ad = await ShowAd(obj_Tester);
      obj_Ad.fullScreenContentCallback!.onAdShowedFullScreenContent!(obj_Ad);
      obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
      await obj_Tester.pumpAndSettle();
      expect(find.text('camera'), findsOneWidget);
      expect(find.text('protected history'), findsNothing);
    },
  );

  testWidgets(
    'Timeout stays locked and stale consent does not affect a retry',
    (obj_Tester) async {
      int int_Verifications = 0;
      await SetGate(
        obj_Tester,
        ValidateAccess: (_) async {
          int_Verifications++;
          return true;
        },
      );
      final func_Previous = obj_Consent.Callback!;
      await obj_Tester.pump(const Duration(seconds: 15));
      expect(find.text('protected history'), findsNothing);
      expect(int_Verifications, 0);
      expect(find.text(AppLanguage.GetText('ads.retry')), findsOneWidget);
      await obj_Tester.tap(find.text(AppLanguage.GetText('ads.retry')));
      await obj_Tester.pump();
      func_Previous();
      await obj_Tester.pump();
      expect(obj_Consent.int_PrivacyChecks, 0);
      expect(obj_Callback, isNull);
      final obj_Ad = await ShowAd(obj_Tester);
      obj_Ad.fullScreenContentCallback!.onAdShowedFullScreenContent!(obj_Ad);
      obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
      await obj_Tester.pumpAndSettle();
      expect(find.text('protected history'), findsOneWidget);
      expect(int_Verifications, 1);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Consent refusal does not request an ad or expose records', (
    obj_Tester,
  ) async {
    obj_Consent.CanRequest = false;
    await SetGate(obj_Tester);
    obj_Consent.Callback!();
    await obj_Tester.pumpAndSettle();
    expect(obj_Callback, isNull);
    expect(find.text('protected history'), findsNothing);
    expect(find.text(AppLanguage.GetText('ads.retry')), findsOneWidget);
  });

  testWidgets('Load failure stays locked', (obj_Tester) async {
    await SetGate(obj_Tester);
    obj_Consent.Callback!();
    await obj_Tester.pump();
    obj_Callback!.onAdFailedToLoad(LoadAdError(3, 'test', 'no fill', null));
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsNothing);
    expect(find.text(AppLanguage.GetText('ads.retry')), findsOneWidget);
  });

  testWidgets('Show exception disposes the ad and stays locked', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_Ad = await ShowAd(obj_Tester, Fail: true);
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(find.text('protected history'), findsNothing);
    expect(find.text(AppLanguage.GetText('ads.retry')), findsOneWidget);
  });

  testWidgets('Display failure callback never counts as watching an ad', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_Ad = await ShowAd(obj_Tester);
    obj_Ad.fullScreenContentCallback!.onAdFailedToShowFullScreenContent!(
      obj_Ad,
      AdError(1, 'test', 'display failure'),
    );
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(find.text('protected history'), findsNothing);
    expect(find.text(AppLanguage.GetText('ads.retry')), findsOneWidget);
  });

  testWidgets('Dismissal without a displayed event stays locked', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_Ad = await ShowAd(obj_Tester);
    obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsNothing);
    expect(obj_Ad.Disposed, isTrue);
  });

  testWidgets('Late loaded ad after timeout is disposed without showing', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    obj_Consent.Callback!();
    await obj_Tester.pump();
    await obj_Tester.pump(const Duration(seconds: 15));
    final obj_Ad = TestInterstitialAd();
    obj_Callback!.onAdLoaded(obj_Ad);
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(obj_Ad.Shows, 0);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('protected history'), findsNothing);
  });

  testWidgets('Leaving entry ignores pending consent completion', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    await obj_Tester.pumpWidget(const MaterialApp(home: Text('camera')));
    obj_Consent.Callback!();
    await obj_Tester.pumpAndSettle();
    expect(find.text('camera'), findsOneWidget);
    expect(obj_Consent.int_PrivacyChecks, 0);
    expect(obj_Tester.takeException(), isNull);
  });
}
