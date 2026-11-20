// ignore_for_file: non_constant_identifier_names, implementation_imports
import 'package:afghanhound_0_0_1/features/attendance/attendance_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';

class BannerConsentInformation extends ConsentInformation {
  bool Allowed = true;
  bool UpdateFails = false;
  int Updates = 0;

  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters Params,
    OnConsentInfoUpdateSuccessListener Success,
    OnConsentInfoUpdateFailureListener Failure,
  ) {
    Updates++;
    if (UpdateFails) {
      Failure(FormError(errorCode: 2, message: 'Offline'));
    } else {
      Success();
    }
  }

  @override
  Future<ConsentStatus> getConsentStatus() async => ConsentStatus.notRequired;
  @override
  Future<bool> canRequestAds() async => Allowed;
  @override
  Future<bool> isConsentFormAvailable() async => false;
  @override
  Future<void> reset() async {}
  @override
  Future<PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async =>
      PrivacyOptionsRequirementStatus.notRequired;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ConsentInformation obj_OriginalConsent;
  late AdInstanceManager obj_OriginalManager;
  late BannerConsentInformation obj_Consent;
  final list_Calls = <MethodCall>[];

  setUp(() {
    obj_OriginalConsent = ConsentInformation.instance;
    obj_OriginalManager = instanceManager;
    obj_Consent = BannerConsentInformation();
    ConsentInformation.instance = obj_Consent;
    instanceManager = AdInstanceManager('plugins.flutter.io/google_mobile_ads');
    list_Calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(instanceManager.channel, (obj_Call) async {
          list_Calls.add(obj_Call);
          if (obj_Call.method == 'MobileAds#initialize') {
            return InitializationStatus({});
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (
          obj_Call,
        ) async {
          if (obj_Call.method == 'resize') {
            return <String, double>{
              'width': (obj_Call.arguments['width'] as num).toDouble(),
              'height': (obj_Call.arguments['height'] as num).toDouble(),
            };
          }
          return obj_Call.method == 'create' ? 1 : null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(instanceManager.channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, null);
    ConsentInformation.instance = obj_OriginalConsent;
    instanceManager = obj_OriginalManager;
  });

  int GetRequests() =>
      list_Calls.where((obj_Call) => obj_Call.method == 'loadBannerAd').length;

  BannerAd GetLatestAd() {
    final obj_Call = list_Calls.lastWhere(
      (obj_Call) => obj_Call.method == 'loadBannerAd',
    );
    return instanceManager.adFor(obj_Call.arguments['adId'] as int) as BannerAd;
  }

  void SetFailure() {
    final obj_Ad = GetLatestAd();
    obj_Ad.listener.onAdFailedToLoad!(
      obj_Ad,
      LoadAdError(2, 'test', 'Network unavailable', null),
    );
  }

  Future<void> SetBanner(
    WidgetTester Obj_Tester, {
    GlobalKey<NavigatorState>? Obj_Navigator,
    bool Bool_Android = true,
  }) async {
    Obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await Obj_Tester.pumpWidget(
      MaterialApp(
        navigatorKey: Obj_Navigator,
        home: Scaffold(
          body: const Text('camera'),
          bottomNavigationBar: AttendanceBanner(
            ValidatePlatform: () => Bool_Android,
          ),
        ),
      ),
    );
    await Obj_Tester.pumpAndSettle();
  }

  testWidgets('Consent denial never requests or repeatedly retries ads', (
    obj_Tester,
  ) async {
    obj_Consent.Allowed = false;
    await SetBanner(obj_Tester);
    await obj_Tester.pump(const Duration(minutes: 4));
    expect(GetRequests(), 0);
    expect(obj_Consent.Updates, 1);
    expect(find.byType(AdWidget), findsNothing);
  });

  testWidgets('Unsupported platforms never start consent or ads', (
    obj_Tester,
  ) async {
    await SetBanner(obj_Tester, Bool_Android: false);
    expect(GetRequests(), 0);
    expect(obj_Consent.Updates, 0);
  });

  testWidgets('Failed banners retry with bounded backoff and no duplicates', (
    obj_Tester,
  ) async {
    await SetBanner(obj_Tester);
    expect(GetRequests(), 1);
    expect(GetLatestAd().adUnitId, 'ca-app-pub-3940256099942544/6300978111');
    for (final int int_Delay in [30, 60, 120, 120]) {
      final int int_Before = GetRequests();
      SetFailure();
      await obj_Tester.pump(Duration(seconds: int_Delay - 1));
      expect(GetRequests(), int_Before);
      await obj_Tester.pump(const Duration(seconds: 1));
      expect(GetRequests(), int_Before + 1);
    }
    await obj_Tester.pump(const Duration(minutes: 4));
    expect(GetRequests(), 5);
    await obj_Tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Background pauses retries and returning resumes one request', (
    obj_Tester,
  ) async {
    await SetBanner(obj_Tester);
    SetFailure();
    obj_Tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await obj_Tester.pump(const Duration(minutes: 4));
    expect(GetRequests(), 1);
    obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await obj_Tester.pump();
    expect(GetRequests(), 2);
    obj_Tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await obj_Tester.pump();
    expect(GetRequests(), 2);
    await obj_Tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Hidden camera waits until its route returns before retrying', (
    obj_Tester,
  ) async {
    final obj_Navigator = GlobalKey<NavigatorState>();
    await SetBanner(obj_Tester, Obj_Navigator: obj_Navigator);
    SetFailure();
    obj_Navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('history')),
      ),
    );
    await obj_Tester.pumpAndSettle();
    await obj_Tester.pump(const Duration(minutes: 2));
    expect(GetRequests(), 1);
    obj_Navigator.currentState!.pop();
    await obj_Tester.pumpAndSettle();
    expect(GetRequests(), 2);
    await obj_Tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Unmounting cancels retries and ignores late ad callbacks', (
    obj_Tester,
  ) async {
    await SetBanner(obj_Tester);
    final obj_Ad = GetLatestAd();
    SetFailure();
    await obj_Tester.pumpWidget(const SizedBox.shrink());
    obj_Ad.listener.onAdLoaded!(obj_Ad);
    await obj_Tester.pump(const Duration(minutes: 4));
    expect(GetRequests(), 1);
    expect(obj_Tester.takeException(), isNull);
  });

  testWidgets(
    'Consent update failure uses only previously permitted requests',
    (obj_Tester) async {
      obj_Consent.UpdateFails = true;
      obj_Consent.Allowed = false;
      await SetBanner(obj_Tester);
      expect(GetRequests(), 0);
      obj_Consent.Allowed = true;
      await obj_Tester.pump(const Duration(seconds: 30));
      expect(GetRequests(), 1);
      await obj_Tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A recovered banner renders once and keeps SDK refresh behavior',
    (obj_Tester) async {
      await SetBanner(obj_Tester);
      SetFailure();
      await obj_Tester.pump(const Duration(seconds: 30));
      final obj_Ad = GetLatestAd();
      obj_Ad.listener.onAdLoaded!(obj_Ad);
      await obj_Tester.pumpAndSettle();
      expect(find.byType(AdWidget), findsOneWidget);
      expect(obj_Tester.getSize(find.byType(AdWidget)), const Size(320, 50));
      await obj_Tester.pump(const Duration(minutes: 4));
      expect(GetRequests(), 2);
      await obj_Tester.pumpWidget(const SizedBox.shrink());
      expect(obj_Tester.takeException(), isNull);
    },
  );
}
