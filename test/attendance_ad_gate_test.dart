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
  int Updates = 0;

  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters Params,
    OnConsentInfoUpdateSuccessListener Success,
    OnConsentInfoUpdateFailureListener Failure,
  ) {
    Updates++;
    Callback = Success;
  }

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
  final list_Logs = <Map<String, Object?>>[];
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
    obj_Original = ConsentInformation.instance;
    obj_Consent = TestConsentInformation();
    ConsentInformation.instance = obj_Consent;
    obj_Callback = null;
    list_Logs.clear();
  });
  tearDown(() => ConsentInformation.instance = obj_Original);

  Future<void> SetGate(
    WidgetTester Obj_Tester, {
    String Title = 'message.attendance_history',
    Future<bool> Function(BuildContext)? ValidateAccess,
    Future<void> Function(InterstitialAdLoadCallback)? LoadAd,
    Future<void> Function(Map<String, Object?>)? WriteLog,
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
          WriteLog: WriteLog ?? (dic_Entry) async => list_Logs.add(dic_Entry),
          LoadAd:
              LoadAd ??
              (obj_Value) async {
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

  for (final bool_Failure in [false, true]) {
    testWidgets(
      'Cancelled PIN returns to camera without exposing history (ad failure: $bool_Failure)',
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
              WriteLog: (dic_Entry) async => list_Logs.add(dic_Entry),
              Child: const Scaffold(body: Text('protected history')),
            ),
          ),
        );
        await obj_Tester.pump();
        await obj_Tester.pump(const Duration(milliseconds: 350));
        if (bool_Failure) {
          for (int int_Attempt = 0; int_Attempt < 2; int_Attempt++) {
            obj_Consent.Callback!();
            await obj_Tester.pump();
            obj_Callback!.onAdFailedToLoad(
              LoadAdError(3, 'test', 'no fill', null),
            );
            await obj_Tester.pump();
          }
        } else {
          final obj_Ad = await ShowAd(obj_Tester);
          obj_Ad.fullScreenContentCallback!.onAdShowedFullScreenContent!(
            obj_Ad,
          );
          obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(
            obj_Ad,
          );
        }
        await obj_Tester.pumpAndSettle();
        expect(find.text('camera'), findsOneWidget);
        expect(find.text('protected history'), findsNothing);
      },
    );
  }

  testWidgets('Two timeouts continue to PIN once and ignore late consent', (
    obj_Tester,
  ) async {
    final obj_Verification = Completer<bool>();
    int int_Verifications = 0;
    await SetGate(
      obj_Tester,
      ValidateAccess: (_) {
        int_Verifications++;
        return obj_Verification.future;
      },
    );
    final func_Previous = obj_Consent.Callback!;
    await obj_Tester.pump(const Duration(seconds: 15));
    expect(find.text('protected history'), findsNothing);
    expect(int_Verifications, 0);
    expect(obj_Consent.Updates, 2);
    func_Previous();
    await obj_Tester.pump();
    expect(obj_Consent.int_PrivacyChecks, 0);
    expect(obj_Callback, isNull);
    await obj_Tester.pump(const Duration(seconds: 15));
    expect(int_Verifications, 1);
    expect(obj_Consent.Updates, 2);
    expect(
      list_Logs.where((dic_Entry) => dic_Entry['stage'] == 'timeout').length,
      2,
    );
    obj_Verification.complete(true);
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsOneWidget);
    expect(int_Verifications, 1);
    await obj_Tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Unavailable consent is retried without requesting unauthorized ads',
    (obj_Tester) async {
      obj_Consent.CanRequest = false;
      await SetGate(obj_Tester);
      obj_Consent.Callback!();
      await obj_Tester.pump();
      expect(obj_Callback, isNull);
      expect(find.text('protected history'), findsNothing);
      expect(obj_Consent.Updates, 2);
      obj_Consent.Callback!();
      await obj_Tester.pumpAndSettle();
      expect(obj_Callback, isNull);
      expect(find.text('protected history'), findsOneWidget);
    },
  );

  testWidgets(
    'Two load failures log SDK details and continue to PIN exactly once',
    (obj_Tester) async {
      final obj_Verification = Completer<bool>();
      int int_Verifications = 0;
      await SetGate(
        obj_Tester,
        ValidateAccess: (_) {
          int_Verifications++;
          return obj_Verification.future;
        },
      );
      obj_Consent.Callback!();
      await obj_Tester.pump();
      final obj_Previous = obj_Callback!;
      final obj_Error = LoadAdError(
        3,
        'test',
        'no fill',
        const ResponseInfo(
          responseId: 'response-123',
          mediationAdapterClassName: 'test.adapter',
          responseExtras: {'excluded': 'not logged'},
        ),
      );
      obj_Previous.onAdFailedToLoad(obj_Error);
      await obj_Tester.pump();
      expect(find.text('protected history'), findsNothing);
      expect(int_Verifications, 0);
      expect(obj_Consent.Updates, 2);
      expect(find.text(AppLanguage.GetText('ads.reloading')), findsOneWidget);
      obj_Previous.onAdFailedToLoad(obj_Error);
      obj_Consent.Callback!();
      await obj_Tester.pump();
      obj_Callback!.onAdFailedToLoad(obj_Error);
      obj_Callback!.onAdFailedToLoad(obj_Error);
      await obj_Tester.pump();
      expect(int_Verifications, 1);
      final list_Failures = list_Logs
          .where((dic_Entry) => dic_Entry['action'] != null)
          .toList();
      expect(list_Failures.map((dic_Entry) => dic_Entry['attempt']), [1, 2]);
      expect(list_Failures.map((dic_Entry) => dic_Entry['action']), [
        'retry',
        'continue_to_access',
      ]);
      for (final dic_Entry in list_Failures) {
        expect(dic_Entry['stage'], 'load');
        expect(dic_Entry['domain'], 'test');
        expect(dic_Entry['code'], 3);
        expect(dic_Entry['errorMessage'], 'no fill');
        expect(dic_Entry['responseID'], 'response-123');
        expect(dic_Entry['adapter'], 'test.adapter');
        expect(dic_Entry.containsKey('responseExtras'), isFalse);
        expect(
          DateTime.parse(dic_Entry['timestampUTC'] as String).isUtc,
          isTrue,
        );
      }
      obj_Verification.complete(true);
      await obj_Tester.pumpAndSettle();
      expect(find.text('protected history'), findsOneWidget);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Show exception disposes the ad and continues', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_First = await ShowAd(obj_Tester, Fail: true);
    expect(obj_First.Disposed, isTrue);
    expect(find.text('protected history'), findsNothing);
    final obj_Ad = await ShowAd(obj_Tester, Fail: true);
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(find.text('protected history'), findsOneWidget);
  });

  testWidgets('Display failure callback disposes the ad and continues', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_Ad = await ShowAd(obj_Tester);
    obj_Ad.fullScreenContentCallback!.onAdFailedToShowFullScreenContent!(
      obj_Ad,
      AdError(1, 'test', 'display failure'),
    );
    await obj_Tester.pump();
    expect(find.text('protected history'), findsNothing);
    final obj_Retry = await ShowAd(obj_Tester);
    obj_Retry.fullScreenContentCallback!.onAdFailedToShowFullScreenContent!(
      obj_Retry,
      AdError(1, 'test', 'display failure'),
    );
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(find.text('protected history'), findsOneWidget);
  });

  testWidgets('Dismissal without a displayed event still allows access', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    final obj_Ad = await ShowAd(obj_Tester);
    obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
    await obj_Tester.pump();
    expect(find.text('protected history'), findsNothing);
    final obj_Retry = await ShowAd(obj_Tester);
    obj_Retry.fullScreenContentCallback!.onAdDismissedFullScreenContent!(
      obj_Retry,
    );
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsOneWidget);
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
    await obj_Tester.pump();
    expect(find.text('protected history'), findsNothing);
    await obj_Tester.pump(const Duration(seconds: 15));
    await obj_Tester.pumpAndSettle();
    expect(obj_Ad.Disposed, isTrue);
    expect(obj_Ad.Shows, 0);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('protected history'), findsOneWidget);
  });

  testWidgets('Initialization exception continues without an ad', (
    obj_Tester,
  ) async {
    await SetGate(
      obj_Tester,
      LoadAd: (_) async => throw StateError('initialization failure'),
    );
    obj_Consent.Callback!();
    await obj_Tester.pump();
    expect(find.text('protected history'), findsNothing);
    obj_Consent.Callback!();
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsOneWidget);
  });

  testWidgets(
    'Timeout in background defers PIN until resumed and does not duplicate it',
    (obj_Tester) async {
      final obj_Verification = Completer<bool>();
      int int_Verifications = 0;
      await SetGate(
        obj_Tester,
        ValidateAccess: (_) {
          int_Verifications++;
          return obj_Verification.future;
        },
      );
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.paused,
      );
      await obj_Tester.pump(const Duration(seconds: 15));
      expect(int_Verifications, 0);
      expect(obj_Consent.Updates, 1);
      expect(find.text('protected history'), findsNothing);
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await obj_Tester.pump();
      expect(obj_Consent.Updates, 2);
      expect(int_Verifications, 0);
      await obj_Tester.pump(const Duration(seconds: 15));
      expect(int_Verifications, 1);
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.paused,
      );
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await obj_Tester.pump();
      expect(int_Verifications, 1);
      obj_Verification.complete(true);
      await obj_Tester.pumpAndSettle();
      expect(find.text('protected history'), findsOneWidget);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('A successful retry waits for the ad to close before PIN', (
    obj_Tester,
  ) async {
    final obj_Verification = Completer<bool>();
    int int_Verifications = 0;
    await SetGate(
      obj_Tester,
      ValidateAccess: (_) {
        int_Verifications++;
        return obj_Verification.future;
      },
    );
    obj_Consent.Callback!();
    await obj_Tester.pump();
    final obj_Previous = obj_Callback!;
    obj_Previous.onAdFailedToLoad(LoadAdError(3, 'test', 'no fill', null));
    await obj_Tester.pump();
    final obj_Ad = await ShowAd(obj_Tester);
    expect(obj_Consent.Updates, 2);
    obj_Ad.fullScreenContentCallback!.onAdShowedFullScreenContent!(obj_Ad);
    obj_Previous.onAdFailedToLoad(LoadAdError(3, 'test', 'late failure', null));
    await obj_Tester.pump(const Duration(seconds: 20));
    expect(int_Verifications, 0);
    expect(find.text('protected history'), findsNothing);
    obj_Ad.fullScreenContentCallback!.onAdDismissedFullScreenContent!(obj_Ad);
    await obj_Tester.pump();
    expect(int_Verifications, 1);
    obj_Verification.complete(true);
    await obj_Tester.pumpAndSettle();
    expect(find.text('protected history'), findsOneWidget);
    expect(
      list_Logs.where(
        (dic_Entry) => dic_Entry['action'] == 'continue_to_access',
      ),
      isEmpty,
    );
    await obj_Tester.pumpWidget(const SizedBox());
  });

  testWidgets('A failing log writer cannot block two failed attempts or PIN', (
    obj_Tester,
  ) async {
    int int_Verifications = 0;
    await SetGate(
      obj_Tester,
      WriteLog: (_) async => throw StateError('storage unavailable'),
      ValidateAccess: (_) async {
        int_Verifications++;
        return true;
      },
    );
    for (int int_Attempt = 0; int_Attempt < 2; int_Attempt++) {
      obj_Consent.Callback!();
      await obj_Tester.pump();
      obj_Callback!.onAdFailedToLoad(LoadAdError(3, 'test', 'no fill', null));
      await obj_Tester.pump();
    }
    await obj_Tester.pumpAndSettle();
    expect(int_Verifications, 1);
    expect(find.text('protected history'), findsOneWidget);
    expect(obj_Tester.takeException(), isNull);
    await obj_Tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Leaving during retry ignores late consent and does not request another ad',
    (obj_Tester) async {
      await SetGate(obj_Tester);
      obj_Consent.Callback!();
      await obj_Tester.pump();
      obj_Callback!.onAdFailedToLoad(LoadAdError(3, 'test', 'no fill', null));
      await obj_Tester.pump();
      final int int_Checks = obj_Consent.int_PrivacyChecks;
      await obj_Tester.pumpWidget(const MaterialApp(home: Text('camera')));
      obj_Consent.Callback!();
      await obj_Tester.pumpAndSettle();
      expect(obj_Consent.int_PrivacyChecks, int_Checks);
      expect(obj_Consent.Updates, 2);
      expect(find.text('camera'), findsOneWidget);
      expect(obj_Tester.takeException(), isNull);
    },
  );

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
