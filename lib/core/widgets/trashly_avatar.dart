import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Circular avatar supporting network images (with error fallback), emoji, or initials.
class TrashlyAvatar extends StatelessWidget {
  const TrashlyAvatar({
    super.key,
    this.imageUrl,
    this.initials,
    this.emoji,
    this.size = 40.0,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
  });

  final String? imageUrl;
  final String? initials;
  final String? emoji;
  final double size;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final resolvedBg = backgroundColor ?? colors.surfaceControl;
    final resolvedBorder = borderColor ?? colors.border;

    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    final Widget visual = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: resolvedBg,
        shape: BoxShape.circle,
        border: Border.all(color: resolvedBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: _AvatarContent(
        imageUrl: imageUrl,
        emoji: emoji,
        initials: initials,
        size: size,
        inkColor: colors.inkPrimary,
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: semanticLabel ?? 'User avatar',
        image: hasImage,
        excludeSemantics: true,
        child: visual,
      );
    }

    void handleTap() {
      unawaited(HapticFeedback.selectionClick());
      onTap?.call();
    }

    return Semantics(
      button: true,
      image: hasImage,
      label: semanticLabel ?? 'User avatar',
      excludeSemantics: true,
      onTap: handleTap,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: handleTap,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: visual,
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarContent extends StatelessWidget {
  const _AvatarContent({
    required this.imageUrl,
    required this.emoji,
    required this.initials,
    required this.size,
    required this.inkColor,
  });

  final String? imageUrl;
  final String? emoji;
  final String? initials;
  final double size;
  final Color inkColor;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final decodeSize = (size * 2).round().clamp(32, 512);
      return Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodeSize,
        cacheHeight: decodeSize,
        errorBuilder: (_, _, _) => _FallbackGlyph(
          emoji: emoji,
          initials: initials,
          size: size,
          inkColor: inkColor,
        ),
      );
    }
    return _FallbackGlyph(
      emoji: emoji,
      initials: initials,
      size: size,
      inkColor: inkColor,
    );
  }
}

class _FallbackGlyph extends StatelessWidget {
  const _FallbackGlyph({
    required this.emoji,
    required this.initials,
    required this.size,
    required this.inkColor,
  });

  final String? emoji;
  final String? initials;
  final double size;
  final Color inkColor;

  @override
  Widget build(BuildContext context) {
    final trimmedEmoji = emoji?.trim();
    if (trimmedEmoji != null && trimmedEmoji.isNotEmpty) {
      return Center(
        child: Text(
          trimmedEmoji,
          style: TextStyle(fontSize: size * 0.48),
        ),
      );
    }

    final raw = (initials ?? '').trim();
    final display = raw.isEmpty
        ? '?'
        : String.fromCharCodes(raw.runes.take(2)).toUpperCase();

    return Center(
      child: Text(
        display,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w600,
          color: inkColor,
        ),
      ),
    );
  }
}
