import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/validators/confession_validator.dart';
import '../providers/confession_provider.dart';

/// New Confession composer screen replicating Stitch 37/38/39 (Light) and
/// 50/51/52 (Dark) with live preview, optional custom clues (up to 5),
/// validation errors, and anti-doxx protection.
class NewConfessionScreen extends ConsumerStatefulWidget {
  const NewConfessionScreen({super.key});

  @override
  ConsumerState<NewConfessionScreen> createState() =>
      _NewConfessionScreenState();
}

class _NewConfessionScreenState extends ConsumerState<NewConfessionScreen> {
  static const int _maxBodyLength = 300;
  static const int _maxClueCount = 5;
  static const int _maxClueLength = 48;

  late final TextEditingController _bodyController;
  final List<TextEditingController> _clueControllers =
      <TextEditingController>[];
  final List<String?> _clueRowErrors = <String?>[];

  bool _postWithoutClues = true;
  bool _isPublishing = false;
  String? _bodyError;

  @override
  void initState() {
    super.initState();
    _bodyController = TextEditingController();
  }

  @override
  void dispose() {
    _bodyController.dispose();
    for (final controller in _clueControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleClose() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.confessions);
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  void _togglePostWithoutClues(bool value) {
    setState(() {
      _postWithoutClues = value;
      if (value) {
        for (var i = 0; i < _clueRowErrors.length; i++) {
          _clueRowErrors[i] = null;
        }
      }
    });
  }

  void _addClueRow() {
    if (_clueControllers.length >= _maxClueCount) {
      return;
    }
    setState(() {
      _clueControllers.add(TextEditingController());
      _clueRowErrors.add(null);
    });
  }

  void _removeClueRow(int index) {
    if (index < 0 || index >= _clueControllers.length) {
      return;
    }
    setState(() {
      _clueControllers[index].dispose();
      _clueControllers.removeAt(index);
      _clueRowErrors.removeAt(index);
    });
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    final rawBody = _bodyController.text;
    final trimmedBody = rawBody.trim();

    String? bodyError;
    if (trimmedBody.isEmpty) {
      bodyError = 'Please write your confession before publishing.';
    } else {
      bodyError = ConfessionValidator.validateBody(rawBody);
    }

    var hasRowError = false;
    final nextRowErrors = List<String?>.filled(_clueControllers.length, null);
    final collectedClues = <String>[];

    if (!_postWithoutClues) {
      for (var i = 0; i < _clueControllers.length; i++) {
        final clue = _clueControllers[i].text.trim();
        if (clue.isEmpty) {
          nextRowErrors[i] = 'Enter a clue or remove empty row.';
          hasRowError = true;
        } else {
          final privacyError = ConfessionValidator.validateClue(clue);
          if (privacyError != null) {
            nextRowErrors[i] = privacyError;
            hasRowError = true;
          } else {
            collectedClues.add(clue);
          }
        }
      }
    }

    if (bodyError != null || hasRowError) {
      setState(() {
        _bodyError = bodyError;
        for (var i = 0; i < nextRowErrors.length; i++) {
          _clueRowErrors[i] = nextRowErrors[i];
        }
      });
      return;
    }

    setState(() => _isPublishing = true);
    final publishError =
        await ref.read(confessionsProvider.notifier).publishConfession(
              body: rawBody,
              customClues: _postWithoutClues ? null : collectedClues,
              postWithoutClues: _postWithoutClues,
            );
    if (!mounted) return;

    if (publishError != null) {
      setState(() {
        _isPublishing = false;
        _bodyError = publishError;
      });
      return;
    }

    setState(() => _isPublishing = false);
    showStitchToast(
      context,
      'Confession published anonymously!',
      icon: Icons.check_circle,
    );
    _handleClose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trimmedBody = _bodyController.text.trim();
    final activeClues = _clueControllers
        .map((c) => c.text.trim())
        .where((c) => c.isNotEmpty)
        .toList(growable: false);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          _NewConfessionHeader(
            isPublishing: _isPublishing,
            onClose: _handleClose,
            onPublish: () => unawaited(_handlePublish()),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = constraints.maxWidth >= 720
                      ? (constraints.maxWidth - 680) / 2
                      : AppSpacing.md;

                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      AppSpacing.md,
                      horizontalPadding,
                      AppSpacing.xxl,
                    ),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurfaceElevated
                                    : colors.surfaceControl,
                                borderRadius: AppRadius.fullAll,
                                border: Border.all(
                                  color: colors.border,
                                  width: 1,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.theater_comedy,
                                      size: 16,
                                      color: isDark
                                          ? const Color(0xFFFB7185)
                                          : colors.roseAccent,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Flexible(
                                      child: Text(
                                        'Posted anonymously',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.inkPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            '${_bodyController.text.length} / $_maxBodyLength',
                            style: AppTypography.tabular(
                              (textTheme.labelSmall ?? const TextStyle())
                                  .copyWith(
                                color: _bodyError != null
                                    ? colors.error
                                    : colors.inkMuted,
                                fontWeight: _bodyError != null
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const ValueKey<String>('new_confession_body_field'),
                        controller: _bodyController,
                        maxLength: _maxBodyLength,
                        minLines: 4,
                        maxLines: 6,
                        buildCounter: (
                          _, {
                          required currentLength,
                          required isFocused,
                          required maxLength,
                        }) =>
                            null,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                        ),
                        onChanged: (_) {
                          setState(() {
                            if (_bodyError != null) {
                              _bodyError = null;
                            }
                          });
                        },
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: _bodyError != null
                              ? colors.accentRedTint.withValues(alpha: 0.4)
                              : (isDark
                                  ? AppColors.darkCardSurface
                                  : colors.surface),
                          hintText: 'Write your confession...',
                          hintStyle: textTheme.bodyMedium?.copyWith(
                            color: colors.inkMuted,
                          ),
                          contentPadding: const EdgeInsets.all(AppSpacing.md),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.inputAll,
                            borderSide: BorderSide(
                              color: _bodyError != null
                                  ? colors.error
                                  : colors.border,
                              width: _bodyError != null ? 1.5 : 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.inputAll,
                            borderSide: BorderSide(
                              color: _bodyError != null
                                  ? colors.error
                                  : (isDark
                                      ? colors.primaryAction
                                      : colors.inkPrimary),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _bodyError != null
                            ? Padding(
                                padding:
                                    const EdgeInsets.only(top: AppSpacing.xs),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.accentRedTint,
                                    borderRadius: AppRadius.mdAll,
                                    border: Border.all(
                                      color: colors.error.withValues(alpha: 0.3),
                                      width: 1,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.error,
                                          size: 16,
                                          color: colors.error,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Expanded(
                                          child: Text(
                                            _bodyError!,
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: colors.error,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TrashlyCard(
                        backgroundColor: isDark
                            ? AppColors.darkCardSurface
                            : colors.surface,
                        borderColor: colors.border,
                        borderRadius: AppRadius.input,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      'Clues (optional)',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      !_postWithoutClues &&
                                              _clueControllers.isNotEmpty
                                          ? '${_clueControllers.length} of $_maxClueCount custom clues'
                                          : 'Up to $_maxClueCount custom clues',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        'Post without clues',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.inkMuted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Semantics(
                                      label: 'Post without clues',
                                      toggled: _postWithoutClues,
                                      child: Switch.adaptive(
                                        value: _postWithoutClues,
                                        onChanged: (val) {
                                          unawaited(
                                            HapticFeedback.selectionClick(),
                                          );
                                          _togglePostWithoutClues(val);
                                        },
                                        activeTrackColor: isDark
                                            ? colors.primaryAction
                                            : colors.inkPrimary,
                                        activeThumbColor: colors.onPrimaryAction,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.topCenter,
                              child: !_postWithoutClues
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        const SizedBox(height: AppSpacing.sm),
                                        Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: colors.border,
                                        ),
                                        const SizedBox(height: AppSpacing.sm),
                                        for (var i = 0;
                                            i < _clueControllers.length;
                                            i++) ...<Widget>[
                                          _ClueInputRow(
                                            controller: _clueControllers[i],
                                            index: i,
                                            maxLength: _maxClueLength,
                                            errorText: _clueRowErrors[i],
                                            onChanged: () {
                                              setState(() {
                                                if (_clueRowErrors[i] != null) {
                                                  _clueRowErrors[i] = null;
                                                }
                                              });
                                            },
                                            onRemove: () => _removeClueRow(i),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                        ],
                                        if (_clueControllers.length <
                                            _maxClueCount)
                                          _DashedAddClueButton(
                                            onPressed: _addClueRow,
                                          ),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xxs,
                        ),
                        child: Text(
                          'PREVIEW',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TrashlyCard(
                        backgroundColor: isDark
                            ? AppColors.darkCardSurface
                            : colors.surface,
                        borderColor: colors.border,
                        borderRadius: AppRadius.input,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkSurfaceElevated
                                        : colors.surfaceControl,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.theater_comedy,
                                    size: 15,
                                    color: colors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    '@anonymous',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  'Just now',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              trimmedBody.isNotEmpty
                                  ? '“$trimmedBody”'
                                  : '“Your confession will appear here...”',
                              style: textTheme.bodyMedium?.copyWith(
                                color: trimmedBody.isNotEmpty
                                    ? colors.inkPrimary
                                    : colors.inkMuted,
                                fontStyle: trimmedBody.isNotEmpty
                                    ? FontStyle.normal
                                    : FontStyle.italic,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (_postWithoutClues)
                              Text(
                                'No clues attached',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.inkMuted,
                                  fontStyle: FontStyle.italic,
                                ),
                              )
                            else if (activeClues.isEmpty)
                              Text(
                                'Add a clue above to preview',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.inkMuted,
                                  fontStyle: FontStyle.italic,
                                ),
                              )
                            else
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                children: <Widget>[
                                  for (final clue in activeClues)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurfaceElevated
                                            : colors.surfaceControl,
                                        borderRadius: AppRadius.fullAll,
                                        border: Border.all(
                                          color: colors.border,
                                          width: 1,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          clue,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.inkPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewConfessionHeader extends StatelessWidget {
  const _NewConfessionHeader({
    required this.isPublishing,
    required this.onClose,
    required this.onPublish,
  });

  final bool isPublishing;
  final VoidCallback onClose;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                TrashlyIconButton(
                  icon: Icons.close,
                  semanticLabel: 'Close',
                  iconSize: 22,
                  visualSize: 40,
                  onPressed: onClose,
                ),
                Expanded(
                  child: Text(
                    'New Confession',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TrashlyButton(
                  label: 'Publish',
                  size: TrashlyButtonSize.compact,
                  isLoading: isPublishing,
                  onPressed: isPublishing ? null : onPublish,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClueInputRow extends StatelessWidget {
  const _ClueInputRow({
    required this.controller,
    required this.index,
    required this.maxLength,
    required this.errorText,
    required this.onChanged,
    required this.onRemove,
  });

  final TextEditingController controller;
  final int index;
  final int maxLength;
  final String? errorText;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: ValueKey<String>('custom_clue_field_$index'),
                controller: controller,
                maxLength: maxLength,
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) =>
                    null,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.inkPrimary,
                ),
                onChanged: (_) => onChanged(),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: hasError
                      ? colors.accentRedTint.withValues(alpha: 0.4)
                      : (isDark
                          ? AppColors.darkSurfaceElevated
                          : colors.surfaceControl),
                  hintText: 'Type a custom clue...',
                  hintStyle: textTheme.bodySmall?.copyWith(
                    color: colors.inkMuted,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 10,
                  ),
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppRadius.mdAll,
                    borderSide: BorderSide(
                      color: hasError ? colors.error : colors.border,
                      width: 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppRadius.mdAll,
                    borderSide: BorderSide(
                      color: hasError
                          ? colors.error
                          : (isDark ? colors.primaryAction : colors.inkPrimary),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TrashlyIconButton(
              icon: Icons.close,
              semanticLabel: 'Remove clue ${index + 1}',
              iconColor: colors.inkMuted,
              backgroundColor: isDark
                  ? AppColors.darkSurfaceElevated
                  : colors.surfaceControl,
              borderColor: colors.border,
              visualSize: 40,
              iconSize: 18,
              onPressed: onRemove,
            ),
          ],
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Text(
              errorText!,
              style: textTheme.labelSmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

class _DashedAddClueButton extends StatelessWidget {
  const _DashedAddClueButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: 'Add a clue',
      child: Material(
        color: isDark ? AppColors.darkSurfaceElevated : colors.surfaceControl,
        borderRadius: AppRadius.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          borderRadius: AppRadius.mdAll,
          child: CustomPaint(
            painter: _DashedRoundedRectPainter(
              color: colors.border,
              radius: AppRadius.md,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.add, size: 18, color: colors.inkPrimary),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Add a clue',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  const _DashedRoundedRectPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return color != oldDelegate.color || radius != oldDelegate.radius;
  }
}
