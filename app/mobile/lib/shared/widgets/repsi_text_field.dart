import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../animations/repsi_motion.dart';
import '../../app/theme/repsi_palette.dart';

class RepsiTextField extends StatefulWidget {
  final String? label;
  final String? hintText;
  final String? initialValue;
  final TextEditingController? controller;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? errorText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final int maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final bool shakeOnError;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;

  const RepsiTextField({
    super.key,
    this.label,
    this.hintText,
    this.initialValue,
    this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.enabled = true,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
    this.focusNode,
    this.shakeOnError = true,
    this.inputFormatters,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
  });

  /// See [_RepsiTextFieldState._togglePassword]. Only tests change it.
  @visibleForTesting
  static bool reopenOnToggle = kIsWeb;

  @override
  State<RepsiTextField> createState() => _RepsiTextFieldState();
}

class _RepsiTextFieldState extends State<RepsiTextField> with SingleTickerProviderStateMixin {
  late FocusNode _focusNode;
  bool _isFocused = false;
  bool _obscureText = true;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -6.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: -4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -4.0, end: 4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 4.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));
  }

  @override
  void didUpdateWidget(RepsiTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.errorText != null && widget.errorText != oldWidget.errorText && widget.shakeOnError) {
      _shakeController.forward(from: 0.0);
    }
  }

  /// Shows or hides the password. In a browser, changing a box that is being typed in cuts it off from
  /// the sign-in form: after leaving it and coming back, no key reached it, not even Backspace. So there
  /// the box is closed first, changed, and opened again with the cursor where it was.
  void _togglePassword() {
    void toggle() => setState(() => _obscureText = !_obscureText);
    if (!RepsiTextField.reopenOnToggle || !_focusNode.hasFocus) return toggle();
    final cursor = widget.controller?.selection;
    _focusNode.unfocus();
    toggle(); // built in the next frame, after the box has closed
    // The browser lets go of the closed box a tick later. Opening the new one before that makes it think
    // the whole page lost focus, and it closes the new one too; so wait for that tick.
    WidgetsBinding.instance.addPostFrameCallback((_) => Timer.run(() {
          if (!mounted) return;
          _focusNode.requestFocus();
          // Opening a box selects all of its text, and the next key would replace the whole password.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final controller = widget.controller;
            if (!mounted || controller == null || cursor == null || !cursor.isValid) return;
            if (cursor.end <= controller.text.length) controller.selection = cursor;
          });
          WidgetsBinding.instance.scheduleFrame();
        }));
  }

  void _handleFocusChange() {
    if (_isFocused != _focusNode.hasFocus) {
      setState(() {
        _isFocused = _focusNode.hasFocus;
      });
    }
  }

  @override
  void dispose() {
    if (widget.focusNode == null) {
      _focusNode.dispose();
    } else {
      _focusNode.removeListener(_handleFocusChange);
    }
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    final Color activeBorderColor = hasError
        ? context.palette.error
        : (_isFocused ? AppColors.primary : (isDark ? AppColors.darkBorder : context.palette.border));

    final double activeBorderWidth = _isFocused ? 1.5 : 1.0;

    // The border belongs to the field itself, so a validation message sits under the box, not in it.
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: BorderSide(color: color, width: width),
        );

    return AnimatedBuilder(
      animation: _shakeAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_shakeAnimation.value, 0),
          child: child,
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.label != null) ...[
            AnimatedDefaultTextStyle(
              duration: RepsiMotion.input,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: hasError
                    ? context.palette.error
                    : (_isFocused ? context.palette.primaryDark : (isDark ? AppColors.darkTextSecondary : context.palette.textSecondary)),
              ),
              child: Text(widget.label!),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          TextFormField(
            controller: widget.controller,
            initialValue: widget.initialValue,
            obscureText: widget.isPassword ? _obscureText : false,
            keyboardType: widget.keyboardType,
            enabled: widget.enabled,
            maxLines: widget.isPassword ? 1 : widget.maxLines,
            minLines: widget.minLines,
            textInputAction: widget.textInputAction,
            focusNode: _focusNode,
            onChanged: widget.onChanged,
            onFieldSubmitted: widget.onSubmitted,
            validator: widget.validator,
            inputFormatters: widget.inputFormatters,
            autofillHints: widget.autofillHints,
            textCapitalization: widget.textCapitalization,
            style: AppTypography.body.copyWith(
              color: isDark ? AppColors.darkText : context.palette.text,
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: AppTypography.body.copyWith(
                color: isDark ? AppColors.darkTextMuted : context.palette.textMuted,
              ),
              prefixIcon: widget.prefixIcon != null
                  ? AnimatedTheme(
                      data: Theme.of(context).copyWith(
                        iconTheme: IconThemeData(
                          color: _isFocused
                              ? AppColors.primary
                              : (isDark ? AppColors.darkTextMuted : context.palette.textSecondary),
                          size: 20,
                        ),
                      ),
                      child: widget.prefixIcon!,
                    )
                  : null,
              suffixIcon: widget.isPassword
                  ? IconButton(
                      icon: Icon(
                        _obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 20,
                        color: _isFocused
                            ? AppColors.primary
                            : (isDark ? AppColors.darkTextMuted : context.palette.textSecondary),
                      ),
                      onPressed: _togglePassword,
                    )
                  : widget.suffixIcon,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: border(activeBorderColor, activeBorderWidth),
              enabledBorder: border(activeBorderColor, activeBorderWidth),
              disabledBorder: border(activeBorderColor, activeBorderWidth),
              focusedBorder: border(activeBorderColor, activeBorderWidth),
              errorBorder: border(context.palette.error, 1),
              focusedErrorBorder: border(context.palette.error, 1.5),
              errorStyle: AppTypography.caption.copyWith(color: context.palette.error, fontSize: 12),
              errorMaxLines: 3,
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : context.palette.surface,
            ),
          ),
          if (hasError) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                widget.errorText!,
                style: AppTypography.caption.copyWith(
                  color: context.palette.error,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
