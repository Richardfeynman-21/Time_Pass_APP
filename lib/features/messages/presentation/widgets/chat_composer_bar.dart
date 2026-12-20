import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_icon_button.dart';

/// Instagram DM-styled bottom composer dock with frosted backdrop,
/// crimson-gradient Camera & Send pills, tactile press scale, media actions,
/// and animated reply-to preview strip.
class ChatComposerBar extends StatefulWidget {
  const ChatComposerBar({
    super.key,
    required this.hintText,
    required this.onSend,
    this.focusNode,
    this.onChanged,
    this.onCameraTap,
    this.onMicTap,
    this.onGalleryTap,
    this.onEmojiTap,
    this.replyPreviewText,
    this.replyPreviewSender,
    this.onCancelReply,
  });

  final String hintText;
  final ValueChanged<String> onSend;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCameraTap;
  final VoidCallback? onMicTap;
  final VoidCallback? onGalleryTap;
  final VoidCallback? onEmojiTap;
  final String? replyPreviewText;
  final String? replyPreviewSender;
  final VoidCallback? onCancelReply;

  @override
  State<ChatComposerBar> createState() => _ChatComposerBarState();
}

class _ChatComposerBarState extends State<ChatComposerBar> {
  final TextEditingController _controller = TextEditingController();
  bool _canSend = false;
  bool _cameraPressed = false;
  bool _sendPressed = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTextChanged)
      ..dispose();
    super.dispose();
  }

  void _onTextChanged() {
    widget.onChanged?.call(_controller.text);
    final nextCanSend = _controller.text.trim().isNotEmpty;
    if (nextCanSend != _canSend) {
      setState(() {
        _canSend = nextCanSend;
      });
    }
  }

  void _handleSend() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      _controller.clear();
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    widget.onSend(trimmed);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final pillBg = isDark ? const Color(0xFF1E1E24) : const Color(0xFFEFEFEF);
    final replyBarBg =
        isDark ? const Color(0xFF121216) : const Color(0xFFF6F7F9);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE5E7EB);
    final accentColor =
        isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final redGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFFF3B5C),
              Color(0xFFE11D48),
              Color(0xFFBE123C),
            ],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFF43F5E),
              Color(0xFFE11D48),
              Color(0xFFC8102E),
            ],
          );

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: bg.withValues(alpha: 0.88),
            border: Border(
              top: BorderSide(color: borderColor, width: 0.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: widget.replyPreviewText != null
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            8,
                            AppSpacing.xs,
                            8,
                          ),
                          decoration: BoxDecoration(
                            color: replyBarBg,
                            border: Border(
                              bottom: BorderSide(color: borderColor, width: 0.5),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 3,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  borderRadius: AppRadius.fullAll,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      'Replying to ${widget.replyPreviewSender ?? 'message'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: accentColor,
                                      ),
                                    ),
                                    Text(
                                      widget.replyPreviewText!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TrashlyIconButton(
                                icon: Icons.close,
                                semanticLabel: 'Cancel reply',
                                iconSize: 18,
                                iconColor: mutedColor,
                                onPressed: widget.onCancelReply,
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm + 4,
                    6,
                    AppSpacing.sm + 4,
                    AppSpacing.xs + 2,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: AppRadius.pillAll,
                      border: Border.all(
                        color: _canSend
                            ? accentColor.withValues(alpha: 0.48)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.07)
                                : Colors.black.withValues(alpha: 0.06)),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        // Crimson Circular Camera Button with tactile bounce
                        Semantics(
                          button: true,
                          label: 'Camera',
                          child: AnimatedScale(
                            scale: _cameraPressed ? 0.90 : 1.0,
                            duration: const Duration(milliseconds: 100),
                            curve: Curves.easeOutCubic,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTapDown: (_) =>
                                    setState(() => _cameraPressed = true),
                                onTapCancel: () =>
                                    setState(() => _cameraPressed = false),
                                onTap: () {
                                  setState(() => _cameraPressed = false);
                                  unawaited(HapticFeedback.selectionClick());
                                  widget.onCameraTap?.call();
                                },
                                borderRadius: AppRadius.fullAll,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: AppSpacing.minTouchTarget,
                                    minHeight: AppSpacing.minTouchTarget,
                                  ),
                                  child: Center(
                                    widthFactor: 1.0,
                                    heightFactor: 1.0,
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        gradient: redGradient,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.photo_camera,
                                        size: 19,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Message... Input (compact Instagram DM pill height)
                        Expanded(
                          child: TextFormField(
                            controller: _controller,
                            focusNode: widget.focusNode,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onFieldSubmitted: (_) => _handleSend(),
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.25,
                              color: inkColor,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              constraints: const BoxConstraints(),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: widget.hintText,
                              hintStyle: TextStyle(
                                fontSize: 14.5,
                                height: 1.25,
                                color: mutedColor,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                        // Right Actions: mic/image/emoji OR Crimson Send pill
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) {
                            return ScaleTransition(
                              scale: Tween<double>(begin: 0.85, end: 1.0)
                                  .animate(animation),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            );
                          },
                          child: _canSend
                              ? Padding(
                                  key: const ValueKey<bool>(true),
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Semantics(
                                    button: true,
                                    label: 'Send message',
                                    child: AnimatedScale(
                                      scale: _sendPressed ? 0.92 : 1.0,
                                      duration:
                                          const Duration(milliseconds: 100),
                                      curve: Curves.easeOutCubic,
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTapDown: (_) => setState(
                                              () => _sendPressed = true),
                                          onTapCancel: () => setState(
                                              () => _sendPressed = false),
                                          onTap: () {
                                            setState(
                                                () => _sendPressed = false);
                                            _handleSend();
                                          },
                                          borderRadius: AppRadius.fullAll,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minWidth:
                                                  AppSpacing.minTouchTarget,
                                              minHeight:
                                                  AppSpacing.minTouchTarget,
                                            ),
                                            child: Center(
                                              widthFactor: 1.0,
                                              heightFactor: 1.0,
                                              child: Container(
                                                height: 36,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 15,
                                                ),
                                                decoration: BoxDecoration(
                                                  gradient: redGradient,
                                                  borderRadius:
                                                      AppRadius.fullAll,
                                                ),
                                                alignment: Alignment.center,
                                                child: const Text(
                                                  'Send',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : Row(
                                  key: const ValueKey<bool>(false),
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    _ComposerMediaIcon(
                                      icon: Icons.mic,
                                      semanticLabel: 'Voice message',
                                      color: inkColor,
                                      onTap: widget.onMicTap,
                                    ),
                                    _ComposerMediaIcon(
                                      icon: Icons.image_outlined,
                                      semanticLabel: 'Photo gallery',
                                      color: inkColor,
                                      onTap: widget.onGalleryTap,
                                    ),
                                    _ComposerMediaIcon(
                                      icon: Icons.sentiment_satisfied_outlined,
                                      semanticLabel: 'Emoji',
                                      color: inkColor,
                                      onTap: widget.onEmojiTap,
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposerMediaIcon extends StatefulWidget {
  const _ComposerMediaIcon({
    required this.icon,
    required this.semanticLabel,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final Color color;
  final VoidCallback? onTap;

  @override
  State<_ComposerMediaIcon> createState() => _ComposerMediaIconState();
}

class _ComposerMediaIconState extends State<_ComposerMediaIcon> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _pressed ? 0.86 : 1.0,
        duration: const Duration(milliseconds: 95),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: () {
              setState(() => _pressed = false);
              unawaited(HapticFeedback.selectionClick());
              widget.onTap?.call();
            },
            borderRadius: AppRadius.fullAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: Icon(widget.icon, size: 20, color: widget.color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
