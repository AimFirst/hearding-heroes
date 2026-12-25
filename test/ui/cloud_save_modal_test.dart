import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/persistence/persistence.dart';
import 'package:herding_heroes/state/town_view_model.dart';
import 'package:herding_heroes/ui/cloud_save_modal.dart';
import 'package:herding_heroes/ui/hcaptcha_widget.dart';
import 'package:herding_heroes/ui/ui_widgets.dart';

class _ModalFakeCloudStore implements CloudSaveStore {
  _ModalFakeCloudStore({this.siteKey});

  final StreamController<CloudAccountInfo?> _authController =
      StreamController<CloudAccountInfo?>.broadcast();

  final String? siteKey;
  CloudAccountInfo? _account;
  CloudAuthException? nextAuthError;
  String? capturedSignInToken;
  String? capturedSignUpToken;

  @override
  bool get isConfigured => true;

  @override
  String? get hcaptchaSiteKey => siteKey;

  @override
  CloudAccountInfo? get currentAccount => _account;

  @override
  Stream<CloudAccountInfo?> get authStateChanges => _authController.stream;

  @override
  Future<CloudAccountInfo> signUpWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    capturedSignUpToken = captchaToken;
    if (nextAuthError != null) {
      throw nextAuthError!;
    }
    final CloudAccountInfo info = CloudAccountInfo(
      userId: 'u-1',
      email: email.trim(),
    );
    _account = info;
    _authController.add(info);
    return info;
  }

  @override
  Future<CloudAccountInfo> signInWithEmailPassword({
    required String email,
    required String password,
    String? captchaToken,
  }) async {
    capturedSignInToken = captchaToken;
    if (nextAuthError != null) {
      throw nextAuthError!;
    }
    final CloudAccountInfo info = CloudAccountInfo(
      userId: 'u-1',
      email: email.trim(),
    );
    _account = info;
    _authController.add(info);
    return info;
  }

  @override
  Future<void> signOut() async {
    _account = null;
    _authController.add(null);
  }

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<CloudSaveSummary?> fetchSummary() async => null;

  @override
  Future<SaveSnapshot?> downloadSave() async => null;

  @override
  Future<CloudPushResult> pushSave({
    required SaveSnapshot snapshot,
    required int expectedRevision,
  }) async {
    return CloudPushResult.ok(
      saveRevision: expectedRevision + 1,
      updatedAtUtc: DateTime.utc(2026, 12, 25),
    );
  }

  Future<void> dispose() => _authController.close();
}

void main() {
  Widget wrapApp(Widget child) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(430, 900)),
        child: Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(builder: (BuildContext context) => child),
          ],
        ),
      ),
    );
  }

  ({
    KeyValueSaveStore localStore,
    _ModalFakeCloudStore cloudStore,
    LocalSaveController localController,
    SyncCoordinator coordinator,
  }) buildHarness({String? siteKey}) {
    final KeyValueSaveStore localStore =
        KeyValueSaveStore(InMemoryKeyValueStorage());
    final _ModalFakeCloudStore cloudStore =
        _ModalFakeCloudStore(siteKey: siteKey);
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel viewModel = TownViewModel(engine);
    final LocalSaveController localController = LocalSaveController(
      engine: engine,
      viewModel: viewModel,
      store: localStore,
      deviceId: 'device-test',
      periodicInterval: const Duration(hours: 1),
    )..start();
    final SyncCoordinator coordinator = SyncCoordinator(
      engine: engine,
      viewModel: viewModel,
      localStore: localStore,
      localSaveController: localController,
      cloudStore: cloudStore,
      deviceId: 'device-test',
      milestoneDebounce: const Duration(seconds: 60),
      periodicSyncInterval: const Duration(hours: 1),
    )..start();
    return (
      localStore: localStore,
      cloudStore: cloudStore,
      localController: localController,
      coordinator: coordinator,
    );
  }

  testWidgets('hCaptcha gates Submit, forwards token, and resets on error and tab switch',
      (WidgetTester tester) async {
    final harness = buildHarness(
      siteKey: '10000000-ffff-ffff-ffff-000000000001',
    );
    addTearDown(() async {
      harness.coordinator.dispose();
      harness.localController.dispose();
      await harness.cloudStore.dispose();
    });

    int resetCount = 0;
    ValueChanged<String?>? emitToken;

    await tester.pumpWidget(
      wrapApp(
        CloudSaveModal(
          coordinator: harness.coordinator,
          hcaptchaBuilder: ({
            required String siteKey,
            required HCaptchaController controller,
            required ValueChanged<String?> onTokenChanged,
            ValueChanged<String>? onError,
          }) {
            emitToken = onTokenChanged;
            controller.attachResetListener(() {
              resetCount += 1;
            });
            return const Text('StubCaptcha');
          },
        ),
      ),
    );

    expect(find.text('StubCaptcha'), findsOneWidget);

    GameActionButton submitButton() => tester.widget<GameActionButton>(
          find.byType(GameActionButton).first,
        );

    // Disabled until hCaptcha emits a valid token.
    expect(submitButton().enabled, isFalse);

    // Provide a token and switch auth mode tab -> resets token & disables Submit.
    emitToken?.call('tok_first_attempt');
    await tester.pump();
    expect(submitButton().enabled, isTrue);

    await tester.tap(find.text('Create Account').first);
    await tester.pump();
    expect(resetCount, 1);
    expect(submitButton().enabled, isFalse);

    // Failed submit sends exact token and resets challenge.
    harness.cloudStore.nextAuthError =
        const CloudAuthException('Email already registered.');
    emitToken?.call('tok_signup_attempt');
    await tester.pump();
    expect(submitButton().enabled, isTrue);

    await tester.tap(find.byType(GameActionButton).first);
    await tester.pumpAndSettle();

    expect(harness.cloudStore.capturedSignUpToken, 'tok_signup_attempt');
    expect(resetCount, 2);
    expect(submitButton().enabled, isFalse);
    expect(find.text('Email already registered.'), findsOneWidget);

    // Switch back to Sign In and succeed with a fresh token.
    harness.cloudStore.nextAuthError = null;
    await tester.tap(find.text('Sign In').first);
    await tester.pump();
    expect(resetCount, 3);

    emitToken?.call('tok_signin_ok');
    await tester.pump();
    await tester.tap(find.byType(GameActionButton).first);
    await tester.pumpAndSettle();

    expect(harness.cloudStore.capturedSignInToken, 'tok_signin_ok');
    expect(harness.coordinator.isSignedIn, isTrue);
  });

  testWidgets('Omits hCaptcha widget and enables Submit when sitekey is absent',
      (WidgetTester tester) async {
    final harness = buildHarness(siteKey: null);
    addTearDown(() async {
      harness.coordinator.dispose();
      harness.localController.dispose();
      await harness.cloudStore.dispose();
    });

    await tester.pumpWidget(
      wrapApp(
        CloudSaveModal(
          coordinator: harness.coordinator,
          hcaptchaBuilder: ({
            required String siteKey,
            required HCaptchaController controller,
            required ValueChanged<String?> onTokenChanged,
            ValueChanged<String>? onError,
          }) {
            return const Text('StubCaptcha');
          },
        ),
      ),
    );

    expect(find.text('StubCaptcha'), findsNothing);
    final GameActionButton submit = tester.widget<GameActionButton>(
      find.byType(GameActionButton).first,
    );
    expect(submit.enabled, isTrue);

    await tester.tap(find.byType(GameActionButton).first);
    await tester.pumpAndSettle();
    expect(harness.cloudStore.capturedSignInToken, isNull);
    expect(harness.coordinator.isSignedIn, isTrue);
  });
}
