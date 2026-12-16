import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';

import '../helpers/e2e_environment.dart';
import '../helpers/error_guard.dart';
import '../helpers/layout_assertions.dart';
import '../helpers/rebrand_audit.dart';
import '../helpers/test_harness.dart';
import '../helpers/touch_target_verifier.dart';
import '../helpers/viewport_matrix.dart';

void main() {
  ensureE2eEnvironment();

  group('Global Rebrand & Package Identity Audit', () {
    test(
      'AUDIT_01_static_codebase_has_zero_legacy_timepass_and_valid_trashly_ids',
      () {
        auditCodebaseForLegacyBranding();

        final root = Directory.current.path;
        final pubspec = File('$root/pubspec.yaml').readAsStringSync();
        expect(
          RegExp(r'^name:\s*trashly\s*$', multiLine: true).hasMatch(pubspec),
          isTrue,
        );

        final gradle =
            File('$root/android/app/build.gradle.kts').readAsStringSync();
        expect(gradle, contains('namespace = "com.trashly.app"'));
        expect(gradle, contains('applicationId = "com.trashly.app"'));

        final manifest =
            File('$root/android/app/src/main/AndroidManifest.xml')
                .readAsStringSync();
        expect(manifest, contains('android:label="Trashly"'));

        final mainActivity = File(
          '$root/android/app/src/main/kotlin/com/trashly/app/MainActivity.kt',
        ).readAsStringSync();
        expect(mainActivity, contains('package com.trashly.app'));

        final legacyKotlinDir = Directory(
          '$root/android/app/src/main/kotlin/com/timepass',
        );
        expect(legacyKotlinDir.existsSync(), isFalse);
      },
    );

    test(
      'AUDIT_02_opaque_box_e2e_suite_has_zero_feature_layer_imports',
      () {
        final e2eDir = Directory('${Directory.current.path}/test/e2e');
        expect(e2eDir.existsSync(), isTrue);

        final featureImportPattern = RegExp(
          r'''^\s*(?:import|export|part)\s+['"][^'"]*(?:package:trashly/features/|/features/)''',
          multiLine: true,
        );

        final violations = <String>[];
        for (final entity in e2eDir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) {
            continue;
          }
          final content = entity.readAsStringSync();
          for (final match in featureImportPattern.allMatches(content)) {
            violations.add('${entity.path}: ${match.group(0)?.trim()}');
          }
        }

        expect(
          violations,
          isEmpty,
          reason:
              'Opaque-box E2E tests must never import lib/features/**:\n'
              '${violations.join('\n')}',
        );
      },
    );
  });

  group('Excluded Hidden Screens (19 Stitch hidden:true) Audit', () {
    const excludedHiddenRoutes = <String>[
      '/admin',
      '/admin/moderation',
      '/admin/operations',
      '/admin/bans',
      '/admin/verification',
      '/audio',
      '/clout',
      '/purge',
      '/midnight-purge',
      '/midnight-purge-live',
      '/movies',
      '/movie-picks',
      '/alumni-shell',
      '/alumni',
      '/compose',
    ];

    const excludedHiddenTitles = <String>[
      'Midnight Purge',
      'Moderation Queue',
      'Campus Operations Overview',
      'Campus Movie Picks',
      'Profile & Clout',
      'Clout Badges',
      'Alumni Network Shell',
      'Hash Bans',
      'Officials & Alumni Verification',
    ];

    testWidgets(
      'AUDIT_03_probing_excluded_hidden_routes_lands_on_404_error_screen',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final hiddenPath in excludedHiddenRoutes) {
            await pumpTrashlyApp(
              tester,
              initialLocation: hiddenPath,
              viewport: Viewports.standardAndroid,
            );

            expect(
              find.text('Page Not Found'),
              findsOneWidget,
              reason:
                  'Excluded hidden route "$hiddenPath" must hit 404 error screen.',
            );
            expect(find.text('404'), findsOneWidget);

            for (final forbiddenTitle in excludedHiddenTitles) {
              expect(
                find.textContaining(forbiddenTitle),
                findsNothing,
                reason:
                    'Excluded hidden screen "$forbiddenTitle" leaked on "$hiddenPath".',
              );
            }

            expectNoLegacyBrandOrAiSlop(tester);
            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            expectNoDeadInteractiveButtons(tester);
          }
        });
      },
    );

    testWidgets(
      'AUDIT_04_four_tab_shell_excludes_audio_purge_and_hidden_destinations_across_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final viewport in <Size>[
            Viewports.standardAndroid,
            Viewports.tabletAndroid,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.feed,
              viewport: viewport,
            );

            const expectedTabs = <String>[
              'Feed',
              'Confess',
              'Campus',
              'Connect',
            ];
            const forbiddenTabs = <String>[
              'Audio',
              'Purge',
              'Midnight Purge',
              'Movies',
              'Movie Picks',
              'Admin',
              'Profile',
              'Alumni',
            ];

            final isCompact = viewport.width < 600.0;
            final navFinder = isCompact
                ? find.byType(StitchFloatingNavBar)
                : find.byType(NavigationRail);
            expect(navFinder, findsOneWidget);

            for (final tab in expectedTabs) {
              expect(
                find.descendant(
                  of: navFinder,
                  matching: isCompact
                      ? find.bySemanticsLabel(tab)
                      : find.text(tab),
                ),
                findsOneWidget,
              );
            }
            for (final forbidden in forbiddenTabs) {
              expect(
                find.descendant(
                  of: navFinder,
                  matching: isCompact
                      ? find.bySemanticsLabel(forbidden)
                      : find.text(forbidden),
                ),
                findsNothing,
              );
            }

            expectNoLegacyBrandOrAiSlop(tester);
            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            expectNoDeadInteractiveButtons(tester);
          }
        });
      },
    );

    testWidgets(
      'AUDIT_05_all_10_canonical_routes_render_cleanly_without_legacy_brand_or_slop',
      (tester) async {
        final canonicalRoutes = <String>[
          AppRoutes.signIn,
          AppRoutes.onboardingIdentity,
          AppRoutes.feed,
          AppRoutes.feedSearch,
          AppRoutes.createPost,
          AppRoutes.threadDetailPath('1'),
          AppRoutes.confessions,
          AppRoutes.campus,
          AppRoutes.connect,
          AppRoutes.messages,
          AppRoutes.chatRevealPath('1'),
          AppRoutes.profile,
        ];

        await guardFlutterErrors(tester, () async {
          for (final route in canonicalRoutes) {
            await pumpTrashlyApp(
              tester,
              initialLocation: route,
              viewport: Viewports.smallAndroid,
            );

            expect(find.text('Page Not Found'), findsNothing);
            expectNoLegacyBrandOrAiSlop(tester);
            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            expectNoDeadInteractiveButtons(tester);
          }
        });
      },
    );
  });
}
