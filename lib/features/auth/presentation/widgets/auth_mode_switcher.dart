import 'dart:async' show unawaited;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/auth_models.dart';

/// Liquid-glass segmented control toggling between Students and Alumni login.
class AuthModeSwitcher extends StatelessWidget {
  const AuthModeSwitcher({
    super.key,
    required this.selectedMode,
    required this.onModeSelected,
    this.compact = false,
  });

  final AuthPortalMode selectedMode;
  final ValueChanged<AuthPortalMode> onModeSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ClipRRect(
      borderRadius: AppRadius.fullAll,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 2 : 5),
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? <Color>[
                      Colors.white.withValues(alpha: 0.09),
                      Colors.white.withValues(alpha: 0.035),
                    ]
                  : <Color>[
                      Colors.white.withValues(alpha: 0.82),
                      Colors.white.withValues(alpha: 0.58),
                    ],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.92),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.45)
                    : const Color(0xFF0F172A).withValues(alpha: 0.06),
                blurRadius: isDark ? 24 : 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _LiquidSwitchPill(
                  label: 'Students',
                  isSelected: selectedMode == AuthPortalMode.student,
                  isDark: isDark,
                  reduceMotion: reduceMotion,
                  onTap: () => onModeSelected(AuthPortalMode.student),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _LiquidSwitchPill(
                  label: 'Alumni',
                  isSelected: selectedMode == AuthPortalMode.alumni,
                  isDark: isDark,
                  reduceMotion: reduceMotion,
                  onTap: () => onModeSelected(AuthPortalMode.alumni),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiquidSwitchPill extends StatelessWidget {
  const _LiquidSwitchPill({
    required this.label,
    required this.isSelected,
    required this.isDark,
    required this.reduceMotion,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool isDark;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isSelected
        ? (isDark ? Colors.white : const Color(0xFF0B0D14))
        : (isDark ? const Color(0xFFA3AABB) : const Color(0xFF4B5366));

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: AppRadius.fullAll,
                gradient: isSelected
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? <Color>[
                                Colors.white.withValues(alpha: 0.20),
                                Colors.white.withValues(alpha: 0.08),
                              ]
                            : const <Color>[
                                Color(0xFFFFFFFF),
                                Color(0xFFF9FAFC),
                              ],
                      )
                    : null,
                border: isSelected
                    ? Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.28)
                            : const Color(0xFFE5232F).withValues(alpha: 0.18),
                      )
                    : null,
                boxShadow: isSelected
                    ? <BoxShadow>[
                        BoxShadow(
                          color: const Color(0xFFE5232F).withValues(
                            alpha: isDark ? 0.34 : 0.14,
                          ),
                          blurRadius: isDark ? 20 : 14,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: -0.01 * 13.5,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
