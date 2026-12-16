import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/profile/presentation/screens/help_feedback_screen.dart';
import 'package:trashly/features/profile/presentation/screens/profile_settings_screen.dart';
import 'package:trashly/features/profile/presentation/widgets/profile_sheets.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('Profile sheets, HelpFeedbackScreen lifecycle & Delete Account dialog',
      () {
    testWidgets(
      'HelpFeedbackScreen survives GoRouter redirect (authenticated -> unauthenticated) while focused with 0 errors',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: const TrashlyApp(),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );
        unawaited(container.read(sessionProvider.notifier).bootstrap());
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go(AppRoutes.profile);
        await tester.pumpAndSettle();
        expect(find.byType(ProfileSettingsScreen), findsOneWidget);

        final helpTile = find.text('Help & feedback');
        await tester.ensureVisible(helpTile);
        await tester.tap(helpTile);
        await tester.pumpAndSettle();

        expect(find.byType(HelpFeedbackScreen), findsOneWidget);

        final feedbackField = find.widgetWithText(
          TextField,
          'Tell us what could be better...',
        );
        await tester.ensureVisible(feedbackField);
        expect(feedbackField, findsOneWidget);
        await tester.tap(feedbackField);
        await tester.enterText(feedbackField, 'Draft feedback before logout');
        await tester.pump();

        // Trigger authenticated -> unauthenticated GoRouter redirect while
        // the Help & Feedback page and focused TextField are open.
        unawaited(container.read(sessionProvider.notifier).clearSessionLocally());
        await tester.pumpAndSettle();

        expect(find.byType(SignInScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showEditBioSheet survives GoRouter redirect (authenticated -> unauthenticated) while focused with 0 errors',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: const TrashlyApp(),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );
        unawaited(container.read(sessionProvider.notifier).bootstrap());
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go(AppRoutes.profile);
        await tester.pumpAndSettle();
        expect(find.byType(ProfileSettingsScreen), findsOneWidget);

        final bioText = find.text(
          'Coffee walks, late-night library marathons & indie cinema.',
        );
        expect(bioText, findsOneWidget);
        await tester.ensureVisible(bioText);
        await tester.tap(bioText);
        await tester.pumpAndSettle();

        expect(find.text('Edit bio'), findsOneWidget);
        final bioField = find.byType(TextField).last;
        await tester.tap(bioField);
        await tester.enterText(bioField, 'Updated bio before session expiry');
        await tester.pump();

        // Trigger authenticated -> unauthenticated GoRouter redirect while
        // the edit bio sheet and focused TextField are open.
        unawaited(container.read(sessionProvider.notifier).clearSessionLocally());
        await tester.pumpAndSettle();

        expect(find.byType(SignInScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showEditBioSheet and HelpFeedbackScreen feedback form submit cleanly without errors',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        final router = createAppRouter(initialLocation: AppRoutes.profile);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );

        // Edit bio happy path.
        final bioText = find.text(
          'Coffee walks, late-night library marathons & indie cinema.',
        );
        await tester.ensureVisible(bioText);
        await tester.tap(bioText);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField).last,
          'Midnight chai & acoustic jams',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(find.text('Edit bio'), findsNothing);
        expect(
          container.read(profileProvider).bio,
          'Midnight chai & acoustic jams',
        );
        expect(tester.takeException(), isNull);

        // Navigate to Help & Feedback page and submit feedback.
        final helpTile = find.text('Help & feedback');
        await tester.ensureVisible(helpTile);
        await tester.tap(helpTile);
        await tester.pumpAndSettle();

        expect(find.byType(HelpFeedbackScreen), findsOneWidget);
        expect(find.text('admin@trashly.me'), findsWidgets);
        expect(find.text('support@trashly.me'), findsOneWidget);
        expect(find.text('grievance@trashly.me'), findsOneWidget);

        final feedbackField = find.widgetWithText(
          TextField,
          'Tell us what could be better...',
        );
        await tester.ensureVisible(feedbackField);
        await tester.enterText(feedbackField, 'Love the new campus feed!');

        final sendBtn = find.text('Save & Send');
        await tester.ensureVisible(sendBtn);
        await tester.tap(sendBtn);
        await tester.pumpAndSettle();

        expect(find.text('Feedback sent'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Delete account inside HelpFeedbackScreen Keep account cancels and Delete my account confirms',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: const TrashlyApp(),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );
        unawaited(container.read(sessionProvider.notifier).bootstrap());
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go(AppRoutes.profile);
        await tester.pumpAndSettle();

        // Main Profile screen no longer shows Delete account directly.
        expect(find.text('Delete account'), findsNothing);

        final helpTile = find.text('Help & feedback');
        await tester.ensureVisible(helpTile);
        await tester.tap(helpTile);
        await tester.pumpAndSettle();
        expect(find.byType(HelpFeedbackScreen), findsOneWidget);

        final deleteTile = find.text('Delete account');
        await tester.ensureVisible(deleteTile);
        await tester.tap(deleteTile);
        await tester.pumpAndSettle();

        expect(find.text('Delete your account?'), findsOneWidget);
        expect(find.text('Keep account'), findsOneWidget);
        expect(find.text('Delete my account'), findsOneWidget);

        // Cancel via Keep account.
        await tester.tap(find.text('Keep account'));
        await tester.pumpAndSettle();

        expect(find.text('Delete your account?'), findsNothing);
        expect(find.byType(HelpFeedbackScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Re-open and confirm via Delete my account.
        await tester.ensureVisible(deleteTile);
        await tester.tap(deleteTile);
        await tester.pumpAndSettle();

        expect(find.text('Delete your account?'), findsOneWidget);
        await tester.tap(find.text('Delete my account'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(find.text('Delete your account?'), findsNothing);
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showDeleteAccountDialog unit return values for Keep account (false) and Delete my account (true)',
      (tester) async {
        bool? cancelResult;
        bool? confirmResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: <Widget>[
                    TextButton(
                      onPressed: () async {
                        cancelResult = await showDeleteAccountDialog(context);
                      },
                      child: const Text('OpenCancel'),
                    ),
                    TextButton(
                      onPressed: () async {
                        confirmResult = await showDeleteAccountDialog(context);
                      },
                      child: const Text('OpenConfirm'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OpenCancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keep account'));
        await tester.pumpAndSettle();
        expect(cancelResult, isFalse);

        await tester.tap(find.text('OpenConfirm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete my account'));
        await tester.pumpAndSettle();
        expect(confirmResult, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
