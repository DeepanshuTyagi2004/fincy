import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../l10n/gen/app_localizations.dart';
import 'fincy_icon_button.dart';

/// The search field: a search icon, the text on one rule, and a clear button
/// once something is typed. [onChanged] also hears the clear.
class FincySearchField extends StatefulWidget {
  const FincySearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.fieldKey,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;

  /// The key of the inner `TextField`.
  final Key? fieldKey;

  @override
  State<FincySearchField> createState() => _FincySearchFieldState();
}

class _FincySearchFieldState extends State<FincySearchField> {
  TextEditingController? _own;
  TextEditingController get _text =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = FincyType.sized(FincyType.body, ControlTokens.searchText);
    UnderlineInputBorder rule(double width) => UnderlineInputBorder(
      borderSide: BorderSide(color: colors.text, width: width),
    );
    return ValueListenableBuilder(
      valueListenable: _text,
      builder: (context, value, _) => TextField(
        key: widget.fieldKey,
        controller: _text,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        style: style.copyWith(color: colors.text),
        decoration: InputDecoration(
          hintText: widget.hint,
          // Even above and below, so the words sit level with the icon.
          contentPadding: const EdgeInsets.symmetric(
            vertical: ControlTokens.searchGap,
          ),
          hintStyle: style.copyWith(color: colors.soft),
          constraints: const BoxConstraints(
            minHeight: ControlTokens.searchHeight,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(
              end: ControlTokens.searchGap,
            ),
            child: Icon(
              Icons.search_rounded,
              size: ControlTokens.icon,
              color: colors.text,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: value.text.isEmpty
              ? null
              : FincyIconButton(
                  icon: Icons.close_rounded,
                  label: AppLocalizations.of(context).searchClear,
                  onPressed: widget.enabled ? _clear : null,
                ),
          border: rule(ControlTokens.stroke),
          enabledBorder: rule(ControlTokens.stroke),
          disabledBorder: rule(ControlTokens.hairline),
          focusedBorder: rule(ControlTokens.focusWidth),
        ),
      ),
    );
  }
}
