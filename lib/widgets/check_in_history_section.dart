import 'package:flutter/material.dart';

import '../models/member_check_in_history.dart';
import '../utils/instant_display.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'account_empty_panel.dart';

class CheckInHistorySection extends StatelessWidget {
  const CheckInHistorySection({super.key, required this.items});

  final List<MemberCheckInHistoryItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const AccountEmptyPanel(
        icon: Icons.location_on_outlined,
        message:
            'Nenhum check-in registrado ainda. Ao entrar na unidade pelo app, o histórico aparece aqui.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.purpleSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.purple.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              const Icon(Icons.fitness_center_rounded, color: AppColors.purple, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Suas visitas', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} registro${items.length == 1 ? '' : 's'} · mais recentes primeiro',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.item),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, i) => _CheckInRow(item: items[i]),
          ),
        ),
      ],
    );
  }
}

class _CheckInRow extends StatelessWidget {
  const _CheckInRow({required this.item});

  final MemberCheckInHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final dateLabel = formatLocalDateSlash(item.validatedAt);
    final timeLabel = formatLocalTimeHm(item.validatedAt);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.purpleSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.check_circle_outline_rounded, color: AppColors.purple, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.unitName, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  '$dateLabel${timeLabel.isNotEmpty ? ' · $timeLabel' : ''}',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 2),
                Text(item.modalityLabel, style: AppTypography.bodyMuted.copyWith(fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.limeSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              item.statusLabel,
              style: AppTypography.label.copyWith(fontSize: 10, color: AppColors.onLime),
            ),
          ),
        ],
      ),
    );
  }
}