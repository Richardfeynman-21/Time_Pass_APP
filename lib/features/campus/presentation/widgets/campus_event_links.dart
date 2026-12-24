import 'dart:async' show unawaited;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../domain/models/campus_models.dart';
import 'campus_hub_glass_style.dart';

const MethodChannel _externalBrowserChannel =
    MethodChannel('com.trashly.app/oauth');

/// Opens an external `http`/`https` link in the system browser using the
/// existing Android `com.trashly.app/oauth` native browser intent handler.
Future<bool> openExternalEventUrl(String rawUrl) async {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return false;
  }
  try {
    final launched = await _externalBrowserChannel.invokeMethod<bool>(
      'openBrowser',
      <String, dynamic>{'url': uri.toString()},
    );
    return launched == true;
  } catch (_) {
    return false;
  }
}

/// Handles tapping the Register CTA on a [CampusEvent]:
/// - 0 links: shows an informational toast.
/// - 1 link: opens that link directly in the external browser.
/// - 2+ links: opens a chooser sheet so the user picks which link to visit.
Future<void> handleCampusEventRegisterTap(
  BuildContext context,
  CampusEvent event,
) async {
  final links = event.descriptionLinks;
  if (links.isEmpty) {
    showStitchToast(
      context,
      "No registration link found in this event's description.",
      icon: Icons.link_off,
    );
    return;
  }

  if (links.length == 1) {
    await _launchLinkWithFeedback(context, links.first.url);
    return;
  }

  await showCampusEventLinksSheet(
    context,
    eventTitle: event.title,
    links: links,
  );
}

Future<void> _launchLinkWithFeedback(BuildContext context, String url) async {
  final opened = await openExternalEventUrl(url);
  if (!context.mounted) return;
  if (!opened) {
    showStitchToast(
      context,
      'Could not open registration link.',
      icon: Icons.error_outline,
    );
  }
}

/// Bottom sheet presented when an event description contains multiple links.
Future<void> showCampusEventLinksSheet(
  BuildContext context, {
  required String eventTitle,
  required List<CampusEventLink> links,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;

      return SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF0E111C) : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : const Color(0xFF0F172A).withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.2)
                        : const Color(0xFF0F172A).withValues(alpha: 0.14),
                    borderRadius: AppRadius.fullAll,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Choose a link',
                          style: CampusHubGlassStyle.editorial(
                            fontSize: 20,
                            color: CampusHubGlassStyle.inkPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          eventTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: CampusHubGlassStyle.inkMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: Icon(
                      Icons.close,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: links.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (itemContext, index) {
                    final link = links[index];
                    return Material(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFF0F172A).withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          Navigator.of(sheetContext).pop();
                          unawaited(_launchLinkWithFeedback(context, link.url));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: CampusHubGlassStyle.crimson
                                      .withValues(alpha: isDark ? 0.18 : 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.open_in_new,
                                  size: 18,
                                  color:
                                      CampusHubGlassStyle.crimsonText(isDark),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      link.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: CampusHubGlassStyle.inkPrimary(
                                          isDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      link.displayUrl,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: CampusHubGlassStyle.inkMuted(
                                          isDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right,
                                size: 18,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Renders plain text with any `http`/`https`/`www.` URLs highlighted and
/// tappable to open in the system browser.
class CampusLinkedText extends StatefulWidget {
  const CampusLinkedText({
    super.key,
    required this.text,
    this.style,
  });

  final String text;
  final TextStyle? style;

  @override
  State<CampusLinkedText> createState() => _CampusLinkedTextState();
}

class _CampusLinkedTextState extends State<CampusLinkedText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final spans = findCampusEventUrlSpans(widget.text);
    if (spans.isEmpty) {
      return Text(widget.text, style: widget.style);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final linkColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    final linkStyle = (widget.style ?? const TextStyle()).copyWith(
      color: linkColor,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: linkColor.withValues(alpha: 0.7),
    );

    final children = <InlineSpan>[];
    var cursor = 0;
    for (final span in spans) {
      if (span.start > cursor) {
        children.add(TextSpan(text: widget.text.substring(cursor, span.start)));
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () {
          unawaited(HapticFeedback.selectionClick());
          unawaited(_launchLinkWithFeedback(context, span.url));
        };
      _recognizers.add(recognizer);
      children.add(
        TextSpan(
          text: widget.text.substring(span.start, span.end),
          style: linkStyle,
          recognizer: recognizer,
        ),
      );
      cursor = span.end;
    }
    if (cursor < widget.text.length) {
      children.add(TextSpan(text: widget.text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: widget.style, children: children),
    );
  }
}
