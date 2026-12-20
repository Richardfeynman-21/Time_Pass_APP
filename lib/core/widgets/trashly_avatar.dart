import 'dart:async' show unawaited;
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'trashly_cached_image.dart';

/// Random per-item selector for bundled completely-anonymous avatar images.
abstract final class TrashlyAnonAvatars {
  static const List<String> assets = <String>[
    'assets/images/anon_avatar_1.png',
    'assets/images/anon_avatar_2.png',
  ];

  static final math.Random _random = math.Random();
  static final LinkedHashMap<String, String> _assignedByKey =
      LinkedHashMap<String, String>();

  /// Returns one of [assets] chosen in random order for [key], keeping the
  /// assignment stable across scroll rebuilds for the same item key.
  static String assetForKey(String key) {
    final normalized = key.trim();
    if (normalized.isEmpty) {
      return assets[_random.nextInt(assets.length)];
    }
    final existing = _assignedByKey[normalized];
    if (existing != null) return existing;
    final picked = assets[_random.nextInt(assets.length)];
    if (_assignedByKey.length >= 500) {
      _assignedByKey.remove(_assignedByKey.keys.first);
    }
    _assignedByKey[normalized] = picked;
    return picked;
  }

  /// Returns a randomly chosen bundled anonymous avatar asset when the item is
  /// completely anonymous ([isAnon] or `@anonymous` [authorHandle]), or `null`.
  static String? assetForPost({
    required String itemId,
    required String authorHandle,
    bool isAnon = false,
  }) {
    final normalizedHandle = authorHandle.trim().toLowerCase();
    final isCompletelyAnon =
        isAnon || normalizedHandle.isEmpty || normalizedHandle == '@anonymous';
    if (!isCompletelyAnon) return null;
    return assetForKey(itemId);
  }

  @visibleForTesting
  static void resetAssignmentsForTest() => _assignedByKey.clear();
}

/// Circular avatar supporting asset images, network images (with error fallback),
/// emoji, or initials.
class TrashlyAvatar extends StatelessWidget {
  const TrashlyAvatar({
    super.key,
    this.imageUrl,
    this.assetPath,
    this.initials,
    this.emoji,
    this.size = 40.0,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
  });

  final String? imageUrl;
  final String? assetPath;
  final String? initials;
  final String? emoji;
  final double size;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;

  static const List<(Color bg, Color border)> _lightPastelPalettes =
      <(Color, Color)>[
    (AppColors.lightBlueSoft, AppColors.lightBlueAccent),
    (AppColors.lightPurpleTint, AppColors.lightPurple),
    (AppColors.lightRedTint, AppColors.lightRose),
    (AppColors.lightEmeraldSoft, AppColors.lightEmerald),
    (AppColors.lightOrangeTint, AppColors.lightAmber),
  ];

  static (Color bg, Color border) _resolveLightPastel(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _lightPastelPalettes[hash % _lightPastelPalettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final seed = (emoji ?? initials ?? '').trim();
    final (Color autoBg, Color autoBorder) =
        !isDark && backgroundColor == null && seed.isNotEmpty
            ? (() {
                final palette = _resolveLightPastel(seed);
                return (palette.$1, palette.$2.withValues(alpha: 0.28));
              })()
            : (colors.surfaceControl, colors.border);
    final resolvedBg = backgroundColor ?? autoBg;
    final resolvedBorder = borderColor ?? autoBorder;

    final hasAsset = assetPath != null && assetPath!.trim().isNotEmpty;
    final hasImage =
        hasAsset || (imageUrl != null && imageUrl!.trim().isNotEmpty);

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
        assetPath: assetPath,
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
    required this.assetPath,
    required this.emoji,
    required this.initials,
    required this.size,
    required this.inkColor,
  });

  final String? imageUrl;
  final String? assetPath;
  final String? emoji;
  final String? initials;
  final double size;
  final Color inkColor;

  @override
  Widget build(BuildContext context) {
    final decodeSize = (size * 2).round().clamp(32, 512);
    final localAsset = assetPath?.trim();
    if (localAsset != null && localAsset.isNotEmpty) {
      return Image.asset(
        localAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodeSize,
        errorBuilder: (_, _, _) => _FallbackGlyph(
          emoji: emoji,
          initials: initials,
          size: size,
          inkColor: inkColor,
        ),
      );
    }
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return TrashlyCachedImage(
        url: url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodeSize,
        fadeIn: false,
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
