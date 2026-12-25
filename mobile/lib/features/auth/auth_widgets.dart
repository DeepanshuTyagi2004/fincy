import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import 'sign_in_service.dart';

/// The message for a failed sign-in step; null for none or a cancel.
String? signInErrorText(AppLocalizations l10n, SignInFailureKind? kind) =>
    switch (kind) {
      null || SignInFailureKind.cancelled => null,
      SignInFailureKind.unavailable => l10n.signInErrorUnavailable,
      SignInFailureKind.invalidPhone => l10n.signInErrorInvalidPhone,
      SignInFailureKind.invalidCode => l10n.signInErrorInvalidCode,
      SignInFailureKind.codeExpired => l10n.signInErrorCodeExpired,
      SignInFailureKind.tooManyAttempts => l10n.signInErrorTooMany,
      SignInFailureKind.network => l10n.signInErrorNetwork,
      SignInFailureKind.identityConflict => l10n.signInErrorConflict,
      SignInFailureKind.providerUnavailable => l10n.signInErrorProvider,
      SignInFailureKind.invalidReferral => l10n.signInErrorReferral,
      SignInFailureKind.ownerUnreadable => l10n.signInErrorOwnerUnreadable,
      SignInFailureKind.failed => l10n.signInErrorFailed,
    };

/// The line field of the sign-in screens: [hint] is the label above it and
/// [label] what screen readers say for it. [prefix] (the country code) shows at
/// all times.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.hint,
    required this.label,
    this.placeholder,
    this.keyboardType,
    this.formatters,
    this.autofillHints,
    this.maxLength,
    this.prefix,
    this.onChanged,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String hint;
  final String label;
  final String? placeholder;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofillHints;
  final int? maxLength;
  final String? prefix;
  final ValueChanged<String>? onChanged;

  /// Hides what is typed (a password).
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final prefix = this.prefix;
    final style = FincyType.body.copyWith(color: context.fincyColors.text);
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      autofillHints: autofillHints,
      maxLength: maxLength,
      onChanged: onChanged,
      style: style,
      decoration: InputDecoration(
        label: Text(hint, semanticsLabel: label),
        hintText: placeholder,
        counterText: '',
        prefixIcon: prefix == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(end: Space.s8),
                child: Text(
                  prefix,
                  style: style.copyWith(color: context.fincyColors.soft),
                ),
              ),
        prefixIconConstraints: const BoxConstraints(),
      ),
    );
  }
}

/// An error line that screen readers announce.
class AuthError extends StatelessWidget {
  const AuthError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.error),
    ),
  );
}
