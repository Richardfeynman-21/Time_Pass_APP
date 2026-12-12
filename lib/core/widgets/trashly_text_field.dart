import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'trashly_icon_button.dart';

/// Recessed editorial input well with focus border, keyboard inset safety,
/// and an optional >= 48x48dp clear button.
class TrashlyTextField extends StatefulWidget {
  const TrashlyTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hintText,
    this.errorText,
    this.helperText,
    this.prefixIcon,
    this.suffixIcon,
    this.showClearButton = false,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.enabled = true,
    this.autofocus = false,
    this.obscureText = false,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hintText;
  final String? errorText;
  final String? helperText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool showClearButton;
  final int? maxLength;
  final int maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final bool autofocus;
  final bool obscureText;

  @override
  State<TrashlyTextField> createState() => _TrashlyTextFieldState();
}

class _TrashlyTextFieldState extends State<TrashlyTextField> {
  TextEditingController? _internalController;
  bool _hasText = false;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _hasText = _effectiveController.text.isNotEmpty;
    _effectiveController.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant TrashlyTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _internalController)
          ?.removeListener(_handleControllerChanged);
      if (widget.controller != null) {
        _internalController?.dispose();
        _internalController = null;
      }
      _effectiveController.addListener(_handleControllerChanged);
      _hasText = _effectiveController.text.isNotEmpty;
    }
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _internalController?.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    final hasText = _effectiveController.text.isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  void _handleClear() {
    _effectiveController.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final showClear = widget.showClearButton && widget.enabled && _hasText;
    final Widget? resolvedSuffix = showClear
        ? TrashlyIconButton(
            icon: Icons.close,
            semanticLabel: 'Clear text',
            iconColor: colors.inkMuted,
            iconSize: 18,
            visualSize: 32,
            onPressed: _handleClear,
          )
        : widget.suffixIcon;

    final enabledBorder = OutlineInputBorder(
      borderRadius: AppRadius.inputAll,
      borderSide: isDark
          ? BorderSide(color: colors.border, width: 1)
          : BorderSide.none,
    );

    final focusedBorder = OutlineInputBorder(
      borderRadius: AppRadius.inputAll,
      borderSide: BorderSide(
        color: isDark ? colors.primaryAction : colors.inkPrimary,
        width: 1,
      ),
    );

    final errorBorder = OutlineInputBorder(
      borderRadius: AppRadius.inputAll,
      borderSide: BorderSide(color: colors.error, width: 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.label != null) ...<Widget>[
          Text(
            widget.label!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(
              color: colors.inkSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        TextFormField(
          controller: _effectiveController,
          focusNode: widget.focusNode,
          enabled: widget.enabled,
          autofocus: widget.autofocus,
          obscureText: widget.obscureText,
          maxLength: widget.maxLength,
          maxLines: widget.obscureText ? 1 : widget.maxLines,
          minLines: widget.obscureText ? null : widget.minLines,
          textInputAction: widget.textInputAction,
          keyboardType: widget.keyboardType,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          scrollPadding: const EdgeInsets.all(AppSpacing.xl),
          style: textTheme.bodyMedium?.copyWith(color: colors.inkPrimary),
          decoration: InputDecoration(
            filled: true,
            fillColor: colors.surfaceRecessed,
            hintText: widget.hintText,
            errorText: widget.errorText,
            helperText: widget.helperText,
            prefixIcon: widget.prefixIcon,
            suffixIcon: resolvedSuffix,
            suffixIconConstraints: resolvedSuffix == null
                ? null
                : const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            border: enabledBorder,
            enabledBorder: enabledBorder,
            disabledBorder: enabledBorder,
            focusedBorder: focusedBorder,
            errorBorder: errorBorder,
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: AppRadius.inputAll,
              borderSide: BorderSide(color: colors.error, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
