import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';

final RegExp _kLegacyBrandRegex = RegExp(
  r'time[\s_-]*pass',
  caseSensitive: false,
);

final RegExp _kLegacyInitialismRegex = RegExp(r'\bTP\b');
final RegExp _kFakeIosClockRegex = RegExp(r'\b(?:why\s*)?9:41\b', caseSensitive: false);

const List<String> _kStitchAiSlopPhrases = <String>[
  "Contacts Admins's",
  'High Chutney Volume Forecast',
  'Cryptographic thread integrity verified',
  'Campus Mesh Active',
  '842 verified nodes online',
  'Encrypted ephemeral indexing',
  'Zero-Knowledge Architecture',
  'Zero-Knowledge Student Encryption',
  'Cryptographic Identity Shield',
  'zero plain-text audit trails',
  'NITW Mesh Net',
  'P2P Encrypted',
  'Zero-Trace Campus Discretion',
  'Ephemeral campus whispers & verified relays',
  '142 anonymous matches sparked tonight',
  'Clue registered! Clout score +10',
  'Campus Decryption Pool',
  'Cryptographically sealed',
  'Anti-doxx system',
  'Pitch: Low Harmonic Shift',
  '128 kbps Encrypted',
  'IIT-M Zone',
  'Lorem ipsum',
];

const List<String> _kCaseSensitiveAiSlopPhrases = <String>[
  'Ug & PG STUDENT',
];

const Set<String> _kExcludedDirNames = <String>{
  '.gradle',
  '.dart_tool',
  '.git',
  'build',
};

const Set<String> _kAndroidScanExtensions = <String>{
  '.gradle',
  '.kts',
  '.xml',
  '.kt',
  '.java',
  '.properties',
};

/// Scans `lib/**/*.dart`, `pubspec.yaml`, and `android/` config/sources
/// (excluding `.gradle/`, `build/`, `.dart_tool/`, `.git/`, and `test/e2e/`)
/// for any legacy `timepass` / `time pass` branding and verifies canonical
/// Trashly package/Android identifiers.
void auditCodebaseForLegacyBranding({String? projectRoot}) {
  final rootDir = Directory(projectRoot ?? Directory.current.path);
  final pubspecFile = File('${rootDir.path}/pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    throw StateError(
      'Cannot locate pubspec.yaml under projectRoot "${rootDir.path}".',
    );
  }

  final filesToScan = <File>[pubspecFile];

  void collectFiles(Directory dir, Set<String> extensions) {
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync(recursive: false, followLinks: false)) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is Directory) {
        if (_kExcludedDirNames.contains(name)) continue;
        collectFiles(entity, extensions);
      } else if (entity is File) {
        final dotIdx = name.lastIndexOf('.');
        final ext = dotIdx == -1 ? '' : name.substring(dotIdx).toLowerCase();
        if (extensions.contains(ext)) {
          filesToScan.add(entity);
        }
      }
    }
  }

  collectFiles(Directory('${rootDir.path}/lib'), const <String>{'.dart'});
  collectFiles(Directory('${rootDir.path}/android'), _kAndroidScanExtensions);

  final violations = <String>[];
  for (final file in filesToScan) {
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_kLegacyBrandRegex.hasMatch(line)) {
        violations.add('${file.path}:${i + 1}: ${line.trim()}');
      }
    }
  }

  expect(
    violations,
    isEmpty,
    reason: 'Legacy TimePass branding found in codebase:\n'
        '${violations.join('\n')}',
  );

  // Verify exact Trashly package & Android branding anchors
  final pubspecContent = pubspecFile.readAsStringSync();
  expect(
    RegExp(r'^name:\s*trashly\s*$', multiLine: true).hasMatch(pubspecContent),
    isTrue,
    reason: 'pubspec.yaml must declare `name: trashly`.',
  );

  final appGradle = File('${rootDir.path}/android/app/build.gradle.kts');
  expect(appGradle.existsSync(), isTrue);
  final gradleContent = appGradle.readAsStringSync();
  expect(
    gradleContent.contains('namespace = "com.trashly.app"'),
    isTrue,
    reason: 'android/app/build.gradle.kts must set namespace = "com.trashly.app".',
  );
  expect(
    gradleContent.contains('applicationId = "com.trashly.app"'),
    isTrue,
    reason:
        'android/app/build.gradle.kts must set applicationId = "com.trashly.app".',
  );

  final manifest =
      File('${rootDir.path}/android/app/src/main/AndroidManifest.xml');
  expect(manifest.existsSync(), isTrue);
  expect(
    manifest.readAsStringSync().contains('android:label="Trashly"'),
    isTrue,
    reason: 'AndroidManifest.xml must declare android:label="Trashly".',
  );

  final mainActivity = File(
    '${rootDir.path}/android/app/src/main/kotlin/com/trashly/app/MainActivity.kt',
  );
  expect(
    mainActivity.existsSync(),
    isTrue,
    reason: 'MainActivity.kt must reside under com/trashly/app/.',
  );
  expect(
    mainActivity.readAsStringSync().contains('package com.trashly.app'),
    isTrue,
    reason: 'MainActivity.kt must declare `package com.trashly.app`.',
  );
}

/// Walks all visible `Text`, `RichText`, `EditableText`, `InputDecorator`,
/// `Tooltip`, and `Semantics` nodes in the active widget tree, asserting zero
/// legacy brand occurrences (`timepass`, `time pass`, standalone `TP`), zero
/// fake `9:41` iOS status strings, and zero Stitch AI-slop copy.
void expectNoLegacyBrandOrAiSlop(WidgetTester tester) {
  final collectedStrings = <String>[];

  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (text.trim().isNotEmpty) {
      collectedStrings.add(text);
    }
  }

  for (final element in find.byType(RichText).evaluate()) {
    final widget = element.widget as RichText;
    final text = widget.text.toPlainText();
    if (text.trim().isNotEmpty) {
      collectedStrings.add(text);
    }
  }

  for (final element in find.byType(EditableText).evaluate()) {
    final widget = element.widget as EditableText;
    final text = widget.controller.text;
    if (text.trim().isNotEmpty) {
      collectedStrings.add(text);
    }
  }

  for (final element in find.byType(InputDecorator).evaluate()) {
    final widget = element.widget as InputDecorator;
    final dec = widget.decoration;
    for (final candidate in <String?>[
      dec.labelText,
      dec.hintText,
      dec.helperText,
      dec.errorText,
      dec.prefixText,
      dec.suffixText,
      dec.counterText,
    ]) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        collectedStrings.add(candidate);
      }
    }
  }

  for (final element in find.byType(Tooltip).evaluate()) {
    final widget = element.widget as Tooltip;
    for (final candidate in <String?>[
      widget.message,
      widget.richMessage?.toPlainText(),
    ]) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        collectedStrings.add(candidate);
      }
    }
  }

  for (final element in find.byType(Semantics).evaluate()) {
    final widget = element.widget as Semantics;
    final SemanticsProperties props = widget.properties;
    for (final candidate in <String?>[
      props.label,
      props.hint,
      props.value,
      props.tooltip,
    ]) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        collectedStrings.add(candidate);
      }
    }
  }

  final violations = <String>[];

  for (final text in collectedStrings) {
    if (_kLegacyBrandRegex.hasMatch(text)) {
      violations.add('Legacy TimePass string found: "$text"');
    }
    if (_kLegacyInitialismRegex.hasMatch(text)) {
      violations.add('Legacy "TP" initialism found: "$text"');
    }
    if (_kFakeIosClockRegex.hasMatch(text)) {
      violations.add('Fake iOS status-bar timestamp ("9:41") found: "$text"');
    }

    final lower = text.toLowerCase();
    for (final slop in _kStitchAiSlopPhrases) {
      if (lower.contains(slop.toLowerCase())) {
        violations.add('Stitch AI-slop phrase "$slop" found in: "$text"');
      }
    }
    for (final slop in _kCaseSensitiveAiSlopPhrases) {
      if (text.contains(slop)) {
        violations.add('Stitch AI-slop phrase "$slop" found in: "$text"');
      }
    }
  }

  if (violations.isNotEmpty) {
    fail(
      'Rebrand / AI-slop audit failed:\n'
      '${violations.toSet().map((v) => ' - $v').join('\n')}',
    );
  }
}

/// Verifies visible interactive buttons are wired (`onPressed != null`),
/// permitting disabled buttons only when their label matches an entry in
/// [allowedDisabledLabels].
void expectNoDeadInteractiveButtons(
  WidgetTester tester, {
  Set<String> allowedDisabledLabels = const <String>{},
}) {
  final violations = <String>[];

  bool isAllowedDisabled(String label) {
    if (allowedDisabledLabels.isEmpty) return false;
    final lower = label.toLowerCase();
    return allowedDisabledLabels.any(
      (allowed) => lower.contains(allowed.toLowerCase()),
    );
  }

  String extractChildLabel(Widget widget) {
    final textFinder = find.descendant(
      of: find.byWidget(widget),
      matching: find.byType(Text),
    );
    final texts = textFinder.evaluate();
    if (texts.isNotEmpty) {
      final t = texts.first.widget as Text;
      return t.data ?? t.textSpan?.toPlainText() ?? '';
    }
    return '';
  }

  for (final element in find.byType(TrashlyButton).evaluate()) {
    final button = element.widget as TrashlyButton;
    if (button.onPressed == null && !isAllowedDisabled(button.label)) {
      violations.add('Dead TrashlyButton("${button.label}") has onPressed == null');
    }
  }

  for (final element in find.byType(TrashlyIconButton).evaluate()) {
    final button = element.widget as TrashlyIconButton;
    if (button.onPressed == null && !isAllowedDisabled(button.semanticLabel)) {
      violations.add(
        'Dead TrashlyIconButton("${button.semanticLabel}") has onPressed == null',
      );
    }
  }

  for (final element in find.byType(ElevatedButton).evaluate()) {
    final button = element.widget as ElevatedButton;
    final label = extractChildLabel(button);
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add('Dead ElevatedButton("$label") has onPressed == null');
    }
  }

  for (final element in find.byType(FilledButton).evaluate()) {
    final button = element.widget as FilledButton;
    final label = extractChildLabel(button);
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add('Dead FilledButton("$label") has onPressed == null');
    }
  }

  for (final element in find.byType(TextButton).evaluate()) {
    final button = element.widget as TextButton;
    final label = extractChildLabel(button);
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add('Dead TextButton("$label") has onPressed == null');
    }
  }

  for (final element in find.byType(OutlinedButton).evaluate()) {
    final button = element.widget as OutlinedButton;
    final label = extractChildLabel(button);
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add('Dead OutlinedButton("$label") has onPressed == null');
    }
  }

  for (final element in find.byType(IconButton).evaluate()) {
    final button = element.widget as IconButton;
    final label = button.tooltip ?? '';
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add('Dead IconButton("$label") has onPressed == null');
    }
  }

  for (final element in find.byType(FloatingActionButton).evaluate()) {
    final button = element.widget as FloatingActionButton;
    final label = button.tooltip ?? extractChildLabel(button);
    if (button.onPressed == null && !isAllowedDisabled(label)) {
      violations.add(
        'Dead FloatingActionButton("$label") has onPressed == null',
      );
    }
  }

  if (violations.isNotEmpty) {
    fail(
      'Dead button audit failed:\n${violations.map((v) => ' - $v').join('\n')}',
    );
  }
}
