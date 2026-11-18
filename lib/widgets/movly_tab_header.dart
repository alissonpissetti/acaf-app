import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'movly_account_header_button.dart';

/// Cabeçalho simples para abas internas (ex.: Minha conta).
class MovlyTabHeader extends StatelessWidget {
  const MovlyTabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.topSafeArea = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Desliga quando o bloco de marca acima já aplicou [SafeArea] superior.
  final bool topSafeArea;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        top: topSafeArea,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 8, AppSpacing.pageX, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppTypography.pageTitle.copyWith(fontSize: 24)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 6),
                          Text(subtitle!, style: AppTypography.pageSubtitle),
                        ],
                      ],
                    ),
                  ),
                  trailing ??
                      const MovlyAccountHeaderButton(
                        backgroundColor: AppColors.surfaceMuted,
                        padding: 4,
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
