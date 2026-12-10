import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show UpiQr, parseUpiQr;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/auth_state.dart';
import '../../app/clock.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/scan_to_pay.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/scan_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'scan_camera.dart';
import 'scan_frame.dart';
import 'upi_app_choice.dart';

/// The UPI QR scanner (`/scan`). A UPI QR is remembered for matching the
/// payment's SMS, then handed to the user's UPI app at once, with no screen
/// in between. It shows no financial data, so it opens without the app lock.
/// While Scan to pay is switched off the route says so instead.
class ScanPage extends ConsumerWidget {
  const ScanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(scanToPayProvider) ? const _Scanner() : const _ScanOff();
}

class _ScanOff extends ConsumerWidget {
  const _ScanOff();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.scanTitle),
          Expanded(
            child: EmptyState(
              icon: Icons.qr_code_scanner,
              title: l10n.scanOffTitle,
              message: l10n.scanOffMessage,
              actionLabel: l10n.scanOffAction,
              onAction: () =>
                  unawaited(ref.read(scanToPayProvider.notifier).set(true)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Scanner extends ConsumerStatefulWidget {
  const _Scanner();

  @override
  ConsumerState<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends ConsumerState<_Scanner> {
  late final ScanCamera _camera = ref.read(scanCameraFactoryProvider)();
  StreamSubscription<String>? _codes;
  String? _lastCode;
  DateTime? _lastAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _codes = _camera.codes.listen((raw) => unawaited(_onCode(raw)));
  }

  @override
  void dispose() {
    unawaited(_codes?.cancel());
    // After the whole subtree is gone: the torch button below still listens
    // to the camera while this state is being disposed.
    final camera = _camera;
    scheduleMicrotask(camera.dispose);
    super.dispose();
  }

  /// Ends the scanner. A locked app goes to the lock: a pop would show the
  /// screen under the scanner (Home), and the router does not re-check a pop.
  /// Otherwise it goes back, or to Home when nothing is under it.
  void _close() {
    if (ref.read(authStateProvider) is Locked) {
      context.go(Routes.lock);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  /// A code the camera keeps seeing is handled once per [ScanTokens.repeatWindow];
  /// while one is being handled, every other is ignored.
  bool _isRepeat(String raw) {
    final now = ref.read(clockSourceProvider)();
    final at = _lastAt;
    final repeat =
        raw == _lastCode &&
        at != null &&
        now.difference(at) < ScanTokens.repeatWindow;
    if (!repeat) {
      _lastCode = raw;
      _lastAt = now;
    }
    return repeat;
  }

  Future<void> _onCode(String raw) async {
    if (_busy || _isRepeat(raw)) return;
    _busy = true;
    try {
      final qr = parseUpiQr(raw);
      if (qr == null) {
        _say(AppLocalizations.of(context).scanNotUpi);
      } else {
        // A light tap the moment the code is read: the scan feels instant.
        unawaited(HapticFeedback.mediumImpact());
        await _handOff(qr);
      }
    } finally {
      _busy = false;
    }
  }

  /// Opens the UPI app at once; the scan is stored alongside, never waited
  /// for, so a slow store cannot hold the payment up.
  Future<void> _handOff(UpiQr qr) async {
    unawaited(_remember(qr));
    var opened = false;
    try {
      opened = await openUpiPayment(context, ref, qr.uri);
    } on Object {
      // A hand-off that fails is the same to the user as no UPI app.
    }
    if (!mounted) return;
    if (opened) {
      _close();
    } else {
      _say(AppLocalizations.of(context).scanNoUpiApp);
    }
  }

  Future<void> _remember(UpiQr qr) async {
    try {
      await ref.read(engineProvider).recordScan(qr);
    } on Object {
      // The scan only helps to categorise the SMS later; a failure to keep it
      // must not stop the payment.
    }
  }

  Future<void> _pickFromGallery() async {
    final l10n = AppLocalizations.of(context);
    final List<String>? codes;
    try {
      codes = await _camera.pickFromGallery();
    } on Object {
      if (mounted) _say(l10n.scanGalleryFailed);
      return;
    }
    if (!mounted || codes == null) return;
    if (codes.isEmpty) {
      _say(l10n.scanNoCodeInPicture);
      return;
    }
    await _onCode(codes.first);
  }

  /// The newest message replaces the last: a code in view must not queue a
  /// message for every frame it is seen.
  void _say(String message) {
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    showFincySnack(messenger, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locked = ref.watch(authStateProvider) is Locked;
    final inset = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: !locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      // The picture runs under the status bar and the home indicator, so no
      // FincyScaffold; the camera is dark, so the bar icons stay light.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: context.fincyColors.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              _preview(l10n),
              _hint(context, l10n),
              Positioned(
                top: inset.top + Space.s8,
                left: Space.s16,
                right: Space.s16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ScanGlass(
                      child: SizedBox.square(
                        dimension: Space.minTarget,
                        child: BackButton(
                          color: ScanLook.onGlass,
                          onPressed: _close,
                        ),
                      ),
                    ),
                    _TorchButton(camera: _camera),
                  ],
                ),
              ),
              Positioned(
                bottom: inset.bottom + Space.s24,
                left: Space.s16,
                right: Space.s16,
                // Rises above a snack, so "Couldn't read" never covers it.
                child: FincyBottomBar(
                  child: Center(child: _GalleryPill(onTap: _pickFromGallery)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A short line under the frame. At large text it would crowd the frame and
  /// the buttons, and the screen explains itself without it.
  Widget _hint(BuildContext context, AppLocalizations l10n) {
    if (stackButtons(context)) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    return Positioned(
      top: ScanFrame.rectFor(size).bottom + Space.s24,
      left: Space.s24,
      right: Space.s24,
      child: ScanHint(text: l10n.scanHint),
    );
  }

  /// A state that is not the camera: the plain screen with one translucent
  /// card, centred.
  Widget _stateCard(Widget state) => ColoredBox(
    color: context.fincyColors.bg,
    child: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ScanLook.cardMaxWidth,
              maxHeight: ScanLook.cardMaxHeight,
            ),
            child: ScanGlass(radius: Radii.card, themed: true, child: state),
          ),
        ),
      ),
    ),
  );

  Widget _preview(AppLocalizations l10n) => _camera.preview(
    overlay: (_) => const ScanFrame(),
    loading: (_) => _stateCard(LoadingState(message: l10n.scanStarting)),
    denied: (_) => _stateCard(
      PermissionState(
        title: l10n.scanPermissionTitle,
        message: l10n.scanPermissionMessage,
        actionLabel: l10n.scanOpenSettings,
        onAction: () => unawaited(ref.read(hostApiProvider).openAppSettings()),
      ),
    ),
    failed: (_) => _stateCard(
      ErrorState(
        title: l10n.scanErrorTitle,
        message: l10n.scanErrorMessage,
        actionLabel: l10n.scanRetry,
        onAction: () => unawaited(_camera.restart()),
      ),
    ),
  );
}

/// The hint under the frame: light text with a soft shadow, readable on any
/// picture.
class ScanHint extends StatelessWidget {
  const ScanHint({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
      color: ScanLook.onGlass,
      shadows: const [
        Shadow(blurRadius: ScanLook.hintShadowBlur, color: ScanLook.hintShadow),
      ],
    ),
  );
}

class _GalleryPill extends StatelessWidget {
  const _GalleryPill({required this.onTap});

  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) => ScanGlass(
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.pill),
        onTap: () => unawaited(onTap()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.photo_library_outlined,
                  size: ScanLook.pillIcon,
                ),
                const SizedBox(width: Space.s8),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context).scanGallery,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge!.copyWith(color: ScanLook.onGlass),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _TorchButton extends StatelessWidget {
  const _TorchButton({required this.camera});

  final ScanCamera camera;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: camera.torchOn,
      builder: (context, on, _) => ScanGlass(
        selected: on,
        child: SizedBox.square(
          dimension: Space.minTarget,
          child: IconButton(
            color: ScanLook.onGlass,
            tooltip: on ? l10n.scanTorchOff : l10n.scanTorchOn,
            icon: Icon(on ? Icons.flash_on : Icons.flash_off),
            onPressed: () => unawaited(camera.toggleTorch()),
          ),
        ),
      ),
    );
  }
}
