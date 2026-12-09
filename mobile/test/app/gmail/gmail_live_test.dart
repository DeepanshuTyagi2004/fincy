import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/gmail/gmail_live.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sync extends GmailSync {
  _Sync(super.ref);

  int polls = 0;

  @override
  Future<void> poll() async => polls++;
}

void main() {
  late ProviderContainer container;
  late _Sync sync;
  late GmailLive live;

  void open(AuthState auth) {
    container = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(auth),
        gmailSyncProvider.overrideWith(_Sync.new),
      ],
    );
    sync = container.read(gmailSyncProvider) as _Sync;
    live = container.read(gmailLiveProvider);
  }

  Future<void> after(WidgetTester tester, int seconds) =>
      tester.pump(Duration(seconds: seconds));

  AuthNotifier auth() => container.read(authStateProvider.notifier);

  testWidgets('resumed and Ready: a poll every 15 s', (tester) async {
    open(const Ready());
    live.setResumed(true);
    await after(tester, 14);
    expect(sync.polls, 0);
    await after(tester, 1);
    expect(sync.polls, 1);
    await after(tester, 30);
    expect(sync.polls, 3);
    container.dispose();
  });

  testWidgets('paused: no more polls; resumed: they start again', (
    tester,
  ) async {
    open(const Ready());
    live.setResumed(true);
    await after(tester, 15);
    live.setResumed(false);
    await after(tester, 60);
    expect(sync.polls, 1);
    live
      ..setResumed(true)
      ..setResumed(true);
    await after(tester, 15);
    expect(sync.polls, 2);
    container.dispose();
  });

  testWidgets(
    'not Ready: no timer; Ready starts it; lock and sign-out stop it',
    (tester) async {
      open(const SignedOut());
      live.setResumed(true);
      await after(tester, 60);
      expect(sync.polls, 0);
      auth().ready();
      await after(tester, 15);
      expect(sync.polls, 1);
      auth().lock();
      await after(tester, 60);
      expect(sync.polls, 1);
      auth().ready();
      await after(tester, 15);
      expect(sync.polls, 2);
      auth().signOut();
      await after(tester, 60);
      expect(sync.polls, 2);
      container.dispose();
    },
  );

  testWidgets('stop and dispose end the timer', (tester) async {
    open(const Ready());
    live.setResumed(true);
    live.stop();
    await after(tester, 60);
    expect(sync.polls, 0);
    live.setResumed(true);
    container.dispose();
    await after(tester, 60);
    expect(sync.polls, 0);
  });
}
