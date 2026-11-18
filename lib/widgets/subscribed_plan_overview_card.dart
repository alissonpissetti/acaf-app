import 'package:flutter/material.dart';

import '../models/connect_product_plan.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Card único: assinatura Movly (cobrança mensal) + vínculo na unidade (sem segunda mensalidade).
class SubscribedPlanOverviewCard extends StatelessWidget {
  const SubscribedPlanOverviewCard({
    super.key,
    required this.connect,
    this.gymSub,
    this.onChangePlan,
    this.compact = false,
  });

  final ActiveConnectSubscription? connect;
  final ActiveGymSubscription? gymSub;
  final VoidCallback? onChangePlan;

  /// Menos padding e sem botão — útil na aba de planos.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (connect == null && gymSub == null) return const SizedBox.shrink();

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (connect != null)
            _MovlySubscriptionSection(
              subscription: connect!,
              compact: compact,
              onChangePlan: onChangePlan,
            ),
          if (connect != null && gymSub != null)
            Divider(height: 1, thickness: 1, color: AppColors.border.withValues(alpha: 0.85)),
          if (gymSub != null) _UnitLinkSection(gymSub: gymSub!, hasMovlyAbove: connect != null),
        ],
      ),
    );
  }
}

class _MovlySubscriptionSection extends StatelessWidget {
  const _MovlySubscriptionSection({
    required this.subscription,
    required this.compact,
    this.onChangePlan,
  });

  final ActiveConnectSubscription subscription;
  final bool compact;
  final VoidCallback? onChangePlan;

  @override
  Widget build(BuildContext context) {
    final tierLabel = subscription.planName.replaceFirst(RegExp(r'^Connect\s+'), '').trim();

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.purpleSurface,
            Color(0xFFF7FCF0),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, compact ? 14 : 16, 16, compact ? 14 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.purpleSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.workspace_premium_rounded, color: AppColors.purple, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Assinatura Movly',
                    style: AppTypography.cardTitle.copyWith(fontSize: 15),
                  ),
                ),
                _StatusChip(label: 'Ativo'),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tierLabel,
              style: AppTypography.cardTitle.copyWith(fontSize: 22, color: AppColors.movlyPurpleDeep),
            ),
            const SizedBox(height: 6),
            Text(
              'R\$ ${subscription.pricePerMonth.toStringAsFixed(2)}/mês',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.purple,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Desde ${_formatDate(subscription.since)} · débito recorrente',
              style: AppTypography.bodyMuted.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.credit_card_rounded, size: 16, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Text(
                  '${subscription.cardBrand} · final ${subscription.cardLastFour}',
                  style: AppTypography.caption,
                ),
              ],
            ),
            if (!compact && onChangePlan != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onChangePlan,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.purple,
                    side: const BorderSide(color: AppColors.purple),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Alterar plano'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.limeSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.lime.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(color: AppColors.orangeDark, fontSize: 11),
      ),
    );
  }
}

class _UnitLinkSection extends StatelessWidget {
  const _UnitLinkSection({required this.gymSub, required this.hasMovlyAbove});

  final ActiveGymSubscription gymSub;
  final bool hasMovlyAbove;

  @override
  Widget build(BuildContext context) {
    final tierLabel = gymSub.planName.replaceFirst(RegExp(r'^Connect\s+'), '').trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(Icons.home_work_rounded, color: AppColors.purple, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasMovlyAbove ? 'Academia principal vinculada' : 'Vínculo na unidade',
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.foregroundSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(gymSub.gymName, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                const SizedBox(height: 6),
                Text(
                  hasMovlyAbove
                      ? '$tierLabel · modalidades e check-in nesta unidade'
                      : '$tierLabel · ative a assinatura Movly para o benefício completo',
                  style: AppTypography.bodyMuted.copyWith(fontSize: 13),
                ),
                if (hasMovlyAbove) ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_rounded, size: 16, color: AppColors.orange),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Incluso no seu plano Movly — sem custo adicional na unidade.',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.orangeDark,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';