import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final singleLine = subtitle == null;
    final titleStyle = singleLine
        ? AppTypography.sectionTitle.copyWith(fontSize: 15, height: 1.2)
        : AppTypography.sectionTitle.copyWith(height: 1.25);

    final action = actionLabel != null && onAction != null
      ? TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: AppColors.primary,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(actionLabel!, style: AppTypography.caption),
        )
      : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.item),
      child: singleLine
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: titleStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (action != null) action,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: titleStyle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle!, style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
                    ],
                  ),
                ),
                if (action != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: action,
                  ),
              ],
            ),
    );
  }
}
