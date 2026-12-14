import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Labelled text field. The label sits above the field so long Arabic labels
/// are never clipped, and [serverError] shows validation coming from the API.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.serverError,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.obscure = false,
    this.maxLines = 1,
    this.minLines,
    this.autofillHints,
    this.inputFormatters,
    this.suffix,
    this.prefixIcon,
    this.enabled = true,
    this.ltr = false,
    this.maxLength,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? serverError;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscure;
  final int? maxLines;
  final int? minLines;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final IconData? prefixIcon;
  final bool enabled;

  /// Forces left-to-right input (emails, phone numbers, links).
  final bool ltr;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          // Read out as the field's own name below, not as loose text.
          child: ExcludeSemantics(child: Text(label, style: context.text.labelLarge)),
        ),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            validator: validator,
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            obscureText: obscure,
            maxLines: obscure ? 1 : maxLines,
            minLines: minLines,
            maxLength: maxLength,
            autofillHints: autofillHints,
            inputFormatters: inputFormatters,
            enabled: enabled,
            textDirection: ltr ? TextDirection.ltr : null,
            textAlign: ltr ? TextAlign.left : TextAlign.start,
            decoration: InputDecoration(
              hintText: hint,
              helperText: helper,
              helperMaxLines: 3,
              errorText: serverError,
              suffixIcon: suffix,
              prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
              counterText: '',
            ),
          ),
        ),
      ],
    );
  }
}

/// Password field with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.serverError,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.isNew = false,
    this.helper,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final String? serverError;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final bool isNew;
  final String? helper;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: widget.label,
      controller: widget.controller,
      validator: widget.validator,
      serverError: widget.serverError,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      helper: widget.helper,
      obscure: _hidden,
      ltr: true,
      autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
      suffix: IconButton(
        tooltip: _hidden ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );
  }
}

/// Common validators with Arabic messages.
abstract final class Validators {
  static String? Function(String?) required(String message) =>
      (value) => (value == null || value.trim().isEmpty) ? message : null;

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'أدخل البريد الإلكتروني.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) return 'صيغة البريد الإلكتروني غير صحيحة.';
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'أدخل كلمة المرور.';
    if (value.length < 8) return 'كلمة المرور 8 أحرف على الأقل.';
    return null;
  }

  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.isEmpty) return 'أدخل رقم الجوال.';
    if (digits.length < 9 || digits.length > 20) return 'رقم الجوال غير صحيح.';
    return null;
  }

  static String? Function(String?) minLength(int length, String message) =>
      (value) => (value == null || value.trim().length < length) ? message : null;
}
