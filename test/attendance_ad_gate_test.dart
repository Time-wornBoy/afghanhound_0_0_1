// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_ad_gate.dart';

class TestConsentInformation extends ConsentInformation {
  VoidCallback? Callback;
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
  Future<bool> canRequestAds() async => false;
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

void main() {
  late ConsentInformation obj_Original;
  late TestConsentInformation obj_Consent;
  setUp(() {
    obj_Original = ConsentInformation.instance;
    obj_Consent = TestConsentInformation();
    ConsentInformation.instance = obj_Consent;
  });
  tearDown(() => ConsentInformation.instance = obj_Original);

  Future<void> SetGate(WidgetTester Obj_Tester) async {
    Obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendanceAdGate(
          ValidatePlatform: () => true,
          Child: const Scaffold(body: Text('history')),
        ),
      ),
    );
  }

  testWidgets('Timeout opens history and ignores late consent callback', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    expect(find.text('history'), findsNothing);
    await obj_Tester.pump(const Duration(seconds: 4));
    expect(find.text('history'), findsOneWidget);
    obj_Consent.Callback!();
    await obj_Tester.pumpAndSettle();
    expect(obj_Consent.int_PrivacyChecks, 0);
    expect(obj_Tester.takeException(), isNull);
  });

  testWidgets('No consent permission opens history without initializing ads', (
    obj_Tester,
  ) async {
    await SetGate(obj_Tester);
    obj_Consent.Callback!();
    await obj_Tester.pumpAndSettle();
    expect(find.text('history'), findsOneWidget);
    expect(obj_Consent.int_PrivacyChecks, 1);
    expect(obj_Tester.takeException(), isNull);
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
