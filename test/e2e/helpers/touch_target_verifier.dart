import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/widgets/trashly_avatar.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';

/// Audits all visible, hit-testable interactive controls on screen for a
/// minimum `[minSize] x [minSize]` dp touch target (default `48.0 x 48.0`),
/// reporting all violations in a single diagnostic failure.
void expectMinimumTouchTargets(
  WidgetTester tester, {
  double minSize = 48.0,
}) {
  final violations = <String>[];
  final checkedElements = <Element>{};

  void checkElement(Element element, String description) {
    if (!checkedElements.add(element)) {
      return;
    }
    final renderObject = element.renderObject;
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return;
    }
    final size = renderObject.size;
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    if (size.width < minSize - 0.01 || size.height < minSize - 0.01) {
      violations.add(
        '$description has hitbox '
        '${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}dp '
        '(< ${minSize.toStringAsFixed(0)}x${minSize.toStringAsFixed(0)}dp)',
      );
    }
  }

  String labelFor(Element element) {
    final widget = element.widget;
    if (widget is TrashlyButton) {
      return 'TrashlyButton("${widget.label}")';
    }
    if (widget is TrashlyIconButton) {
      return 'TrashlyIconButton("${widget.semanticLabel}")';
    }
    if (widget is TrashlyAvatar) {
      return 'TrashlyAvatar("${widget.semanticLabel ?? 'avatar'}")';
    }
    if (widget is FloatingActionButton && widget.tooltip != null) {
      return 'FloatingActionButton("${widget.tooltip}")';
    }
    if (widget is IconButton && widget.tooltip != null) {
      return 'IconButton("${widget.tooltip}")';
    }
    final textDescendant = find.descendant(
      of: find.byWidget(widget),
      matching: find.byType(Text),
    );
    final texts = textDescendant.evaluate();
    if (texts.isNotEmpty) {
      final firstText = texts.first.widget as Text;
      final label = firstText.data ?? firstText.textSpan?.toPlainText() ?? '';
      if (label.trim().isNotEmpty) {
        return '${widget.runtimeType}("${label.trim()}")';
      }
    }
    return '${widget.runtimeType}';
  }

  bool hasAuditedInteractiveAncestor(Element element) {
    var found = false;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is TrashlyButton ||
          w is TrashlyIconButton ||
          w is TrashlyAvatar ||
          w is ElevatedButton ||
          w is FilledButton ||
          w is TextButton ||
          w is OutlinedButton ||
          w is IconButton ||
          w is FloatingActionButton ||
          w is Chip ||
          w is ActionChip ||
          w is FilterChip ||
          w is ChoiceChip ||
          w is InputChip ||
          w is ListTile ||
          w is NavigationBar ||
          w is NavigationRail ||
          w is StitchFloatingNavBar ||
          w is Switch ||
          w is Checkbox ||
          w is Radio<dynamic> ||
          w is DropdownButton<dynamic> ||
          w is PopupMenuButton<dynamic> ||
          w is SegmentedButton<dynamic>) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  // 1. Primary custom and Material interactive widgets
  final primaryTypes = <Type>[
    TrashlyButton,
    TrashlyIconButton,
    ElevatedButton,
    FilledButton,
    TextButton,
    OutlinedButton,
    IconButton,
    FloatingActionButton,
    Chip,
    ActionChip,
    FilterChip,
    ChoiceChip,
    InputChip,
    ListTile,
  ];

  for (final type in primaryTypes) {
    for (final element in find.byType(type).evaluate()) {
      checkElement(element, labelFor(element));
    }
  }

  // 2. Interactive TrashlyAvatar (only when onTap != null)
  for (final element in find.byType(TrashlyAvatar).evaluate()) {
    final avatar = element.widget as TrashlyAvatar;
    if (avatar.onTap != null) {
      checkElement(element, labelFor(element));
    }
  }

  // 3. NavigationBar destination hitboxes (skipping inner indicator pills)
  for (final navBarElement in find.byType(NavigationBar).evaluate()) {
    final destinations = find.descendant(
      of: find.byWidget(navBarElement.widget),
      matching: find.byType(InkResponse),
    );
    for (final destElement in destinations.evaluate()) {
      // Only audit the destination InkResponse whose direct interactive
      // ancestor is NavigationBar (not nested sub-indicators).
      var nestedInkAncestor = false;
      destElement.visitAncestorElements((ancestor) {
        if (ancestor.widget is NavigationBar) {
          return false;
        }
        if (ancestor.widget is InkResponse || ancestor.widget is InkWell) {
          nestedInkAncestor = true;
          return false;
        }
        return true;
      });
      if (!nestedInkAncestor) {
        checkElement(destElement, labelFor(destElement));
      }
    }
  }

  // 4. NavigationRail destination hitboxes
  for (final navRailElement in find.byType(NavigationRail).evaluate()) {
    final destinations = find.descendant(
      of: find.byWidget(navRailElement.widget),
      matching: find.byType(InkResponse),
    );
    for (final destElement in destinations.evaluate()) {
      var nestedInkAncestor = false;
      destElement.visitAncestorElements((ancestor) {
        if (ancestor.widget is NavigationRail) {
          return false;
        }
        if (ancestor.widget is InkResponse || ancestor.widget is InkWell) {
          nestedInkAncestor = true;
          return false;
        }
        return true;
      });
      if (!nestedInkAncestor) {
        checkElement(destElement, labelFor(destElement));
      }
    }
  }

  // 5. Standalone InkWell / InkResponse / GestureDetector with tap handlers
  for (final element in find.byType(InkResponse).evaluate()) {
    final widget = element.widget as InkResponse;
    final hasHandler = widget.onTap != null ||
        widget.onDoubleTap != null ||
        widget.onLongPress != null;
    if (!hasHandler || hasAuditedInteractiveAncestor(element)) {
      continue;
    }
    checkElement(element, labelFor(element));
  }

  for (final element in find.byType(GestureDetector).evaluate()) {
    final widget = element.widget as GestureDetector;
    final hasHandler = widget.onTap != null ||
        widget.onDoubleTap != null ||
        widget.onLongPress != null;
    if (!hasHandler || hasAuditedInteractiveAncestor(element)) {
      continue;
    }
    // Skip GestureDetector automatically owned by an enclosing InkResponse/EditableText.
    var insideSystemControl = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is InkResponse ||
          ancestor.widget is EditableText ||
          ancestor.widget is Scrollable) {
        insideSystemControl = ancestor.widget is! Scrollable;
        if (insideSystemControl) return false;
      }
      return true;
    });
    if (insideSystemControl) {
      continue;
    }
    checkElement(element, labelFor(element));
  }

  if (violations.isNotEmpty) {
    fail(
      'Touch target audit failed (${violations.length} violation(s) < '
      '${minSize.toStringAsFixed(0)}x${minSize.toStringAsFixed(0)}dp):\n'
      '${violations.map((v) => ' - $v').join('\n')}',
    );
  }
}
