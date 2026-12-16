import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../media/media_upload_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'stitch_toast.dart';
import 'trashly_button.dart';
import 'trashly_icon_button.dart';

/// Crop aspect ratio presets available in [TrashlyMediaEditorScreen].
enum MediaCropAspect {
  original('Original', null),
  square('1:1', 1.0),
  fourThree('4:3', 4 / 3),
  threeFour('3:4', 3 / 4),
  sixteenNine('16:9', 16 / 9);

  const MediaCropAspect(this.label, this.ratio);

  final String label;
  final double? ratio;
}

/// Color filter presets rendered live via [ColorFilter.matrix] and baked on save.
enum MediaImageFilter {
  original('Original', null),
  vivid('Vivid', <double>[
    1.22, -0.08, -0.04, 0, 0,
    -0.06, 1.22, -0.06, 0, 0,
    -0.04, -0.08, 1.24, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  bw('B&W', <double>[
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  warm('Warm', <double>[
    1.12, 0.04, 0, 0, 8,
    0, 1.04, 0, 0, 2,
    0, 0, 0.88, 0, -6,
    0, 0, 0, 1, 0,
  ]),
  cool('Cool', <double>[
    0.92, 0, 0.04, 0, -4,
    0, 1.02, 0.04, 0, 0,
    0.04, 0.06, 1.15, 0, 8,
    0, 0, 0, 1, 0,
  ]),
  fade('Fade', <double>[
    0.88, 0.05, 0.05, 0, 16,
    0.04, 0.88, 0.05, 0, 14,
    0.04, 0.05, 0.88, 0, 18,
    0, 0, 0, 1, 0,
  ]);

  const MediaImageFilter(this.label, this.matrix);

  final String label;
  final List<double>? matrix;

  ColorFilter? get colorFilter =>
      matrix == null ? null : ColorFilter.matrix(matrix!);
}

/// Opens the X-style pre-upload image editor (crop aspect, pan/zoom, rotate,
/// flip, and color filters) and returns the edited [PreparedMediaFile], or `null`
/// if the user cancelled.
Future<PreparedMediaFile?> showTrashlyMediaEditor(
  BuildContext context, {
  required PreparedMediaFile initialMedia,
  required MediaUploadService mediaService,
  String confirmLabel = 'Save',
}) {
  return Navigator.of(context, rootNavigator: true).push<PreparedMediaFile>(
    MaterialPageRoute<PreparedMediaFile>(
      fullscreenDialog: true,
      builder: (_) => TrashlyMediaEditorScreen(
        initialMedia: initialMedia,
        mediaService: mediaService,
        confirmLabel: confirmLabel,
      ),
    ),
  );
}

/// Full-screen pre-upload media editor with interactive crop framing, 90-degree
/// rotation, horizontal flip, and real-time color filter presets.
class TrashlyMediaEditorScreen extends StatefulWidget {
  const TrashlyMediaEditorScreen({
    super.key,
    required this.initialMedia,
    required this.mediaService,
    this.confirmLabel = 'Save',
  });

  final PreparedMediaFile initialMedia;
  final MediaUploadService mediaService;
  final String confirmLabel;

  @override
  State<TrashlyMediaEditorScreen> createState() =>
      _TrashlyMediaEditorScreenState();
}

class _TrashlyMediaEditorScreenState extends State<TrashlyMediaEditorScreen> {
  final TransformationController _transformController =
      TransformationController();

  MediaCropAspect _aspect = MediaCropAspect.original;
  MediaImageFilter _filter = MediaImageFilter.original;
  int _quarterTurns = 0;
  bool _flipHorizontal = false;
  bool _isSaving = false;

  ui.Image? _decodedImage;
  Size _viewportSize = Size.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDecodedImage());
  }

  @override
  void dispose() {
    _transformController.dispose();
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _loadDecodedImage() async {
    try {
      final bytes = await widget.initialMedia.file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _decodedImage = frame.image;
      });
    } catch (_) {}
  }

  double get _naturalAspect {
    final img = _decodedImage;
    if (img == null || img.height <= 0 || img.width <= 0) return 4 / 3;
    final rotated = _quarterTurns.isOdd;
    final w = rotated ? img.height.toDouble() : img.width.toDouble();
    final h = rotated ? img.width.toDouble() : img.height.toDouble();
    return w / h;
  }

  double get _effectiveCropAspect => _aspect.ratio ?? _naturalAspect;

  bool get _hasEdits {
    final m = _transformController.value;
    final isIdentityTransform =
        (m.getMaxScaleOnAxis() - 1.0).abs() < 0.01 &&
            m.getTranslation().x.abs() < 1.0 &&
            m.getTranslation().y.abs() < 1.0;
    return _aspect != MediaCropAspect.original ||
        _filter != MediaImageFilter.original ||
        _quarterTurns != 0 ||
        _flipHorizontal ||
        !isIdentityTransform;
  }

  void _rotateRight() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      _transformController.value = Matrix4.identity();
    });
  }

  void _toggleFlip() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _flipHorizontal = !_flipHorizontal;
    });
  }

  void _resetAll() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _aspect = MediaCropAspect.original;
      _filter = MediaImageFilter.original;
      _quarterTurns = 0;
      _flipHorizontal = false;
      _transformController.value = Matrix4.identity();
    });
  }

  Future<void> _saveEdits() async {
    if (_isSaving) return;
    if (!_hasEdits) {
      Navigator.of(context).pop(widget.initialMedia);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final renderedBytes = await renderEditedImagePngBytes(
        sourceFile: widget.initialMedia.file,
        decodedImage: _decodedImage,
        cropAspect: _effectiveCropAspect,
        viewportSize: _viewportSize,
        transform: _transformController.value,
        quarterTurns: _quarterTurns,
        flipHorizontal: _flipHorizontal,
        filter: _filter,
      );
      final prepared = await widget.mediaService.prepareEditedImageBytes(
        renderedBytes,
        displayName: widget.initialMedia.displayName,
      );
      if (!mounted) return;
      Navigator.of(context).pop(prepared);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showStitchToast(
        context,
        'Could not apply photo edits. Please try again.',
        icon: Icons.error_outline,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const accent = AppColors.lightBlueAccent;

    return Scaffold(
      backgroundColor: Colors.black,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              // Top Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    TrashlyIconButton(
                      icon: Icons.close,
                      semanticLabel: 'Cancel media edits',
                      visualSize: AppSpacing.minTouchTarget,
                      iconSize: 22,
                      iconColor: Colors.white,
                      onPressed: _isSaving
                          ? null
                          : () => unawaited(Navigator.of(context).maybePop()),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Edit media',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TrashlyButton(
                      label: _isSaving ? 'Saving...' : widget.confirmLabel,
                      size: TrashlyButtonSize.compact,
                      isLoading: _isSaving,
                      onPressed: _isSaving ? null : () => unawaited(_saveEdits()),
                    ),
                  ],
                ),
              ),

              // Center Crop + Live Filter Canvas
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final aspect = _effectiveCropAspect.clamp(0.4, 2.5);
                        double cropW = constraints.maxWidth;
                        double cropH = cropW / aspect;
                        if (cropH > constraints.maxHeight) {
                          cropH = constraints.maxHeight;
                          cropW = cropH * aspect;
                        }
                        if (cropW > 0 && cropH > 0) {
                          _viewportSize = Size(cropW, cropH);
                        }

                        Widget imageView = Image.file(
                          widget.initialMedia.file,
                          fit: BoxFit.cover,
                          width: cropW,
                          height: cropH,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white54,
                              size: 40,
                            ),
                          ),
                        );

                        if (_quarterTurns != 0) {
                          imageView = RotatedBox(
                            quarterTurns: _quarterTurns,
                            child: imageView,
                          );
                        }
                        if (_flipHorizontal) {
                          imageView = Transform.scale(
                            scaleX: -1,
                            scaleY: 1,
                            child: imageView,
                          );
                        }
                        if (_filter.colorFilter != null) {
                          imageView = ColorFiltered(
                            colorFilter: _filter.colorFilter!,
                            child: imageView,
                          );
                        }

                        return Container(
                          width: cropW,
                          height: cropH,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              InteractiveViewer(
                                transformationController: _transformController,
                                minScale: 1.0,
                                maxScale: 4.0,
                                child: SizedBox(
                                  width: cropW,
                                  height: cropH,
                                  child: imageView,
                                ),
                              ),
                              const IgnorePointer(
                                child: CustomPaint(
                                  painter: _CropGridPainter(),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // Controls: Transform + Crop Aspect + Filter Presets
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1013),
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.1),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Rotate / Flip / Reset row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: <Widget>[
                        _EditorToolButton(
                          icon: Icons.rotate_right,
                          label: 'Rotate',
                          onTap: _rotateRight,
                        ),
                        _EditorToolButton(
                          icon: Icons.flip,
                          label: 'Flip',
                          isActive: _flipHorizontal,
                          activeColor: accent,
                          onTap: _toggleFlip,
                        ),
                        _EditorToolButton(
                          icon: Icons.restart_alt,
                          label: 'Reset',
                          onTap: _resetAll,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Aspect Ratio Pills
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: MediaCropAspect.values.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final preset = MediaCropAspect.values[index];
                          final selected = preset == _aspect;
                          return ChoiceChip(
                            label: Text(preset.label),
                            selected: selected,
                            onSelected: (_) {
                              unawaited(HapticFeedback.selectionClick());
                              setState(() {
                                _aspect = preset;
                                _transformController.value = Matrix4.identity();
                              });
                            },
                            selectedColor: accent.withValues(alpha: 0.25),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.08),
                            side: BorderSide(
                              color: selected
                                  ? accent
                                  : Colors.white.withValues(alpha: 0.16),
                            ),
                            labelStyle: textTheme.labelMedium?.copyWith(
                              color: selected ? accent : Colors.white,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Color Filter Presets
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: MediaImageFilter.values.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final preset = MediaImageFilter.values[index];
                          final selected = preset == _filter;
                          return ChoiceChip(
                            label: Text(preset.label),
                            selected: selected,
                            onSelected: (_) {
                              unawaited(HapticFeedback.selectionClick());
                              setState(() => _filter = preset);
                            },
                            selectedColor: Colors.white,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.08),
                            side: BorderSide(
                              color: selected
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.16),
                            ),
                            labelStyle: textTheme.labelMedium?.copyWith(
                              color: selected ? Colors.black : Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders crop, pan/zoom, rotation, horizontal flip, and [ColorFilter] into
/// PNG bytes capped to [MediaUploadService.maxImageWidth].
Future<Uint8List> renderEditedImagePngBytes({
  required File sourceFile,
  ui.Image? decodedImage,
  required double cropAspect,
  required Size viewportSize,
  required Matrix4 transform,
  required int quarterTurns,
  required bool flipHorizontal,
  required MediaImageFilter filter,
}) async {
  ui.Image? ownedImage;
  var image = decodedImage;
  if (image == null) {
    final bytes = await sourceFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    ownedImage = frame.image;
    image = frame.image;
  }

  try {
    final outW = cropAspect >= 1.0
        ? MediaUploadService.maxImageWidth.toDouble()
        : (MediaUploadService.maxImageWidth * cropAspect).roundToDouble();
    final outH = cropAspect >= 1.0
        ? (MediaUploadService.maxImageWidth / cropAspect).roundToDouble()
        : MediaUploadService.maxImageWidth.toDouble();
    final safeOutW = math.max(1, outW.round());
    final safeOutH = math.max(1, outH.round());

    final vpW = viewportSize.width > 0 ? viewportSize.width : safeOutW.toDouble();
    final vpH =
        viewportSize.height > 0 ? viewportSize.height : safeOutH.toDouble();
    final outScaleX = safeOutW / vpW;
    final outScaleY = safeOutH / vpH;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      Rect.fromLTWH(0, 0, safeOutW.toDouble(), safeOutH.toDouble()),
    );

    canvas.clipRect(
      Rect.fromLTWH(0, 0, safeOutW.toDouble(), safeOutH.toDouble()),
    );

    // Apply InteractiveViewer transform scaled from viewport coordinates to output pixels.
    canvas.save();
    canvas.scale(outScaleX, outScaleY);
    canvas.transform(transform.storage);

    // Center & rotate/flip around viewport center, matching BoxFit.cover.
    canvas.translate(vpW / 2, vpH / 2);
    if (flipHorizontal) {
      canvas.scale(-1, 1);
    }
    if (quarterTurns != 0) {
      canvas.rotate(quarterTurns * (math.pi / 2));
    }

    final srcW = image.width.toDouble();
    final srcH = image.height.toDouble();
    final targetW = quarterTurns.isOdd ? vpH : vpW;
    final targetH = quarterTurns.isOdd ? vpW : vpH;
    final coverScale = math.max(targetW / srcW, targetH / srcH);
    final drawW = srcW * coverScale;
    final drawH = srcH * coverScale;

    final paint = ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      ..isAntiAlias = true;
    if (filter.colorFilter != null) {
      paint.colorFilter = filter.colorFilter;
    }

    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, srcW, srcH),
      Rect.fromCenter(center: Offset.zero, width: drawW, height: drawH),
      paint,
    );
    canvas.restore();

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(safeOutW, safeOutH);
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    rendered.dispose();
    picture.dispose();

    if (byteData == null) {
      return await sourceFile.readAsBytes();
    }
    return byteData.buffer.asUint8List();
  } finally {
    ownedImage?.dispose();
  }
}

class _EditorToolButton extends StatelessWidget {
  const _EditorToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.activeColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? (activeColor ?? Colors.white) : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color.withValues(alpha: isActive ? 1.0 : 0.85),
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropGridPainter extends CustomPainter {
  const _CropGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final dx = size.width * (i / 3);
      final dy = size.height * (i / 3);
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), paint);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
