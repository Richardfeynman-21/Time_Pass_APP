import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_button.dart';

/// Opens the NITW student webmail troubleshooting bottom sheet.
Future<void> showWebmailHelpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final theme = Theme.of(sheetContext);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: SizedBox(
                  width: 36,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.borderSubtle,
                      borderRadius: AppRadius.fullAll,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'NITW Student Webmail Help',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Use your official @student.nitw.ac.in Google account to unlock student channels.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const _HelpTipTile(
                icon: Icons.account_circle_outlined,
                title: 'Switch active Google profile',
                body:
                    'Add your @student.nitw.ac.in account in Android Settings before continuing.',
              ),
              const SizedBox(height: AppSpacing.xs),
              const _HelpTipTile(
                icon: Icons.support_agent_outlined,
                title: 'Account not activated yet?',
                body:
                    'Reach out to the WSDC / Campus Admin helpdesk with your student roll card.',
              ),
              const SizedBox(height: AppSpacing.lg),
              TrashlyButton(
                label: 'Close',
                variant: TrashlyButtonVariant.primary,
                isExpanded: true,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens the NITW Honor Code & Anti-Doxxing Policy modal dialog.
Future<void> showHonorCodeDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (dialogContext) {
      final colors = dialogContext.trashlyColors;
      final theme = Theme.of(dialogContext);

      return AlertDialog(
        title: Text(
          'NITW Honor Code & Anti-Doxxing Policy',
          style: theme.textTheme.titleLarge,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Trashly keeps student feeds anonymous while holding every member accountable to campus safety rules:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const _PolicyRule(
                text:
                    'Never post real names, phone numbers, roll numbers, or private photos without consent.',
              ),
              const SizedBox(height: AppSpacing.xs),
              const _PolicyRule(
                text:
                    'Harassment, targeted bullying, and impersonation result in immediate campus access removal.',
              ),
              const SizedBox(height: AppSpacing.xs),
              const _PolicyRule(
                text:
                    'Your institutional email verifies campus eligibility only and is never shown on public threads.',
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TrashlyButton(
            label: 'Got it',
            variant: TrashlyButtonVariant.primary,
            isExpanded: true,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      );
    },
  );
}

class _HelpTipTile extends StatelessWidget {
  const _HelpTipTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 18, color: colors.inkPrimary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(body, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyRule extends StatelessWidget {
  const _PolicyRule({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Icon(Icons.check_circle_outline,
              size: 16, color: colors.accentGreen),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
