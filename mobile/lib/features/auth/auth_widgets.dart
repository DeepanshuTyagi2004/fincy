import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import 'sign_in_service.dart';
import '../../widgets/fincy_card.dart';

/// The message for a failed sign-in step; null for none or a cancel.
String? signInErrorText(AppLocalizations l10n, SignInFailureKind? kind) =>
    switch (kind) {
      null || SignInFailureKind.cancelled => null,
      SignInFailureKind.unavailable => l10n.signInErrorUnavailable,
      SignInFailureKind.invalidPhone => l10n.signInErrorInvalidPhone,
      SignInFailureKind.invalidCode => l10n.signInErrorInvalidCode,
      SignInFailureKind.tooManyAttempts => l10n.signInErrorTooMany,
      SignInFailureKind.network => l10n.signInErrorNetwork,
      SignInFailureKind.identityConflict => l10n.signInErrorConflict,
      SignInFailureKind.providerUnavailable => l10n.signInErrorProvider,
      SignInFailureKind.invalidReferral => l10n.signInErrorReferral,
      SignInFailureKind.ownerUnreadable => l10n.signInErrorOwnerUnreadable,
      SignInFailureKind.failed => l10n.signInErrorFailed,
    };

/// A glass text field in the Fincy look, as tall as a [Sizes.button] so it
/// lines up with a button beside it. [prefix] (the country code) shows at all
/// times, not only once the field has focus.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.hint,
    required this.label,
    this.keyboardType,
    this.formatters,
    this.autofillHints,
    this.maxLength,
    this.prefix,
    this.textAlign = TextAlign.start,
    this.onChanged,
    this.textStyle,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String hint;
  final String label;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofillHints;
  final int? maxLength;
  final String? prefix;
  final TextAlign textAlign;
  final ValueChanged<String>? onChanged;
  final TextStyle? textStyle;

  /// Hides what is typed (a password).
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = textStyle ?? Theme.of(context).textTheme.titleMedium!;
    final prefix = this.prefix;
    // Pad the line to a button's height; a larger text scale grows the field.
    final line = MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize! * (style.height ?? 1));
    final padY = math.max(Space.s8, (Sizes.phoneFieldHeight - line) / 2);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.pill),
      borderSide: BorderSide(color: colors.bg.withValues(alpha: 0)),
    );
    return Semantics(
      label: label,
      textField: true,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.pill,
        child: TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          autofillHints: autofillHints,
          maxLength: maxLength,
          textAlign: textAlign,
          textAlignVertical: TextAlignVertical.center,
          onChanged: onChanged,
          style: style,
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            prefixIcon: prefix == null
                ? null
                : Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: Space.s24,
                      end: Space.s8,
                    ),
                    child: Text(
                      prefix,
                      style: style.copyWith(color: colors.text2),
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: colors.accent),
            ),
            contentPadding:
                EdgeInsetsDirectional.only(
                  end: Space.s24,
                  top: padY,
                  bottom: padY,
                ).add(
                  prefix == null
                      ? const EdgeInsetsDirectional.only(start: Space.s24)
                      : EdgeInsets.zero,
                ),
          ),
        ),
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
