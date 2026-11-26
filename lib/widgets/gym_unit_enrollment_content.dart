import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/connect_domain.dart';
import '../data/open_hours_format.dart';
import '../data/unit_subscription_plans.dart';
import '../models/gym.dart';
import '../models/gym_network.dart';
import '../models/primary_gym.dart';
import '../navigation/open_connect_plan_tab.dart';
import '../screens/daily_pass_screen.dart';
import '../screens/subscription_screen.dart';
import '../state/app_state.dart';
import 'company_code_entry_sheet.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'connect_primary_button.dart';
import 'gym_description_section.dart';
import 'gym_features_section.dart';
import 'gym_modality_booking_section.dart';
import 'gym_network_contacts_section.dart';
import 'gym_open_hours_section.dart';
import 'gym_unit_address_section.dart';

/// Usuário fora do modo guia (cadastro corporativo ou sessão de membro).
bool userCanPurchaseDailyPass(AppState appState) => !appState.isGuestGuideMode;

/// Barra fixa inferior: diária + academia principal (somente com diária ativa e sessão válida).
Widget? gymUnitStickyActions(BuildContext context, Gym gym) {
  final appState = context.watch<AppState>();
  if (!userCanPurchaseDailyPass(appState) || !gym.offersPurchasableDailyPass) {
    return null;
  }

  final connectSub = appState.activeConnectSubscription;
  final primary = appState.primaryGym;
  final isPrimary = primary?.gymId == gym.id;
  final primaryChangeBlock = isPrimary ? null : appState.primaryGymChangeBlockReason(gymId: gym.id);

  return ConnectStickyActions(
    children: [
      ConnectPrimaryButton(
        label: 'Comprar diária · R\$ ${gym.dailyPassPrice.toStringAsFixed(2)}',
        icon: Icons.qr_code_2_rounded,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => DailyPassScreen(gym: gym)),
          );
        },
      ),
      if (connectSub != null) ...[
        const SizedBox(height: 10),
        if (isPrimary)
          OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.home_work_rounded, size: 20),
            label: const Text('Sua academia principal'),
          )
        else
          OutlinedButton.icon(
            onPressed: primaryChangeBlock != null
                ? null
                : () => _onChoosePrimaryGym(context, gym, appState),
            icon: const Icon(Icons.home_work_outlined, size: 20),
            label: const Text('Escolher como Principal'),
          ),
      ],
    ],
  );
}

void _onChoosePrimaryGym(BuildContext context, Gym gym, AppState appState) async {
  final block = appState.primaryGymChangeBlockReason(gymId: gym.id);
  if (block != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(block), behavior: SnackBarBehavior.floating),
    );
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Escolher como Principal'),
      content: Text(
        'Confirmar ${gym.name} como sua unidade de referência na plataforma?\n\n'
        'Após o primeiro check-in aqui, serão necessários pelo menos '
        '${ConnectDomain.gymSwitchMinCheckinsAtUnitOrDefault} check-ins nesta unidade antes de trocar.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  final error = await appState.trySetPrimaryGym(gymId: gym.id, gymName: gym.name);
  if (error != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
    );
    return;
  }
}

/// Seção «Descrição» abaixo do título do hero (oculta se vazio).
List<Widget> gymUnitDescriptionBlocks(Gym gym) {
  if (gym.trimmedDescription == null) return const [];
  return [
    GymDescriptionSection(description: gym.trimmedDescription),
    const SizedBox(height: AppSpacing.block),
  ];
}

/// Blocos abaixo do hero: local, modalidades, planos, etc.
List<Widget> gymUnitEnrollmentSections(
  BuildContext context,
  Gym gym,
  GymNetwork? network, {
  bool showDescription = true,
  bool showLocationBlock = true,
  bool showNetworkContacts = true,
  bool showOpenHours = true,
}) {
  final appState = context.watch<AppState>();
  final connectSub = appState.activeConnectSubscription;
  final connectPlan = connectPlanForSubscription(connectSub);
  final allPlans = sortedUnitPlans(gym.plans);
  final visiblePlans = unitPlansVisibleForUser(gym.plans, connectSub?.planId);
  final gymSub = appState.activeGymSubscription;
  final hasGymSubHere = gymSub?.gymId == gym.id;
  final unitSubscribeBlock = hasGymSubHere ? null : appState.unitGymSubscriptionBlockReason(gymId: gym.id);
  final social = effectiveNetworkSocial(fromNetwork: network?.social, fromUnit: gym.networkSocial);
  final hasOpenHours = openHoursRows(
    weeklySchedule: gym.weeklySchedule,
    summary: gym.openHours,
  ).isNotEmpty;
  final amenitiesCardChildren = <Widget>[];
  void appendAmenity(Widget child) {
    if (amenitiesCardChildren.isNotEmpty) {
      amenitiesCardChildren.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1),
        ),
      );
    }
    amenitiesCardChildren.add(child);
  }

  if (showOpenHours && hasOpenHours) {
    appendAmenity(
      GymOpenHoursSection(
        weeklySchedule: gym.weeklySchedule,
        summary: gym.openHours,
      ),
    );
  }
  if (gym.modalities.isNotEmpty) {
    appendAmenity(GymModalitiesSection(modalities: gym.modalities));
  }
  if (gym.facilities.isNotEmpty) {
    appendAmenity(GymFacilitiesSection(facilities: gym.facilities));
  }

  return [
    if (showDescription) ...gymUnitDescriptionBlocks(gym),
    if (showLocationBlock) ...[
      Row(
        children: [
          if (gym.hasRating)
            GymEnrollmentInfoPill(icon: Icons.star_rounded, text: gym.rating.toStringAsFixed(1)),
          if (gym.hasRating) const SizedBox(width: 8),
          GymEnrollmentInfoPill(
            icon: Icons.directions_walk_rounded,
            text: '${gym.distanceKm.toStringAsFixed(1)} km',
          ),
          if (network != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                network.name,
                style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.section),
      GymUnitAddressSection(gym: gym),
      if (showNetworkContacts && social != null) ...[
        const SizedBox(height: AppSpacing.section),
        GymNetworkContactsSection(social: social),
      ],
      const SizedBox(height: AppSpacing.block),
    ],
    if (amenitiesCardChildren.isNotEmpty) ...[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: amenitiesCardChildren,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.section),
    ],
    if (!appState.isGuestGuideMode) GymModalityBookingSection(gym: gym),
    if (appState.isGuestGuideMode) ...[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cadastro necessário', style: AppTypography.sectionTitle),
              const SizedBox(height: AppSpacing.tight),
              Text(
                'Contratos, diárias e reservas ficam disponíveis após o cadastro com o código da empresa.',
                style: AppTypography.bodyMuted,
              ),
              const SizedBox(height: AppSpacing.block),
              ConnectPrimaryButton(
                label: 'Cadastrar agora',
                icon: Icons.vpn_key_rounded,
                onPressed: () => openCompanyEnrollmentFlow(context),
              ),
            ],
          ),
        ),
      ),
    ] else ...[
    Text('Como acessar', style: AppTypography.sectionTitle),
    const SizedBox(height: AppSpacing.item),
    if (connectSub == null)
      GymEnrollmentOptionCard(
        icon: Icons.workspace_premium_outlined,
        title: 'Assinatura mensal na unidade',
        subtitle: 'Ative um plano app em Minha conta para ver opções aqui.',
        onTap: () => openConnectPlanTab(context),
      )
    else
      GymEnrollmentOptionCard(
        icon: Icons.card_membership_rounded,
        title: 'Plano na unidade',
        subtitle: visiblePlans.isEmpty
            ? 'Nenhum plano compatível com seu tier Movly nesta unidade.'
            : unitSubscribeBlock != null
                ? unitSubscribeBlock
                : hasGymSubHere
                    ? 'Vínculo ativo · ${gymSub!.planName}'
                    : '${visiblePlans.length} opção${visiblePlans.length == 1 ? '' : 'ões'} no seu tier Movly · sem custo extra',
        onTap: visiblePlans.isEmpty || unitSubscribeBlock != null
            ? () {}
            : () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => SubscriptionScreen(gym: gym)),
                );
              },
      ),
    const SizedBox(height: 12),
    if (userCanPurchaseDailyPass(appState) && gym.offersPurchasableDailyPass)
      GymEnrollmentOptionCard(
        icon: Icons.qr_code_2_rounded,
        title: 'Diária com check-in',
        subtitle: 'Válida hoje · R\$ ${gym.dailyPassPrice.toStringAsFixed(2)}',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => DailyPassScreen(gym: gym)),
          );
        },
      ),
    if (userCanPurchaseDailyPass(appState) && gym.offersPurchasableDailyPass)
      const SizedBox(height: AppSpacing.section),
    if (connectSub != null && appState.primaryGym?.gymId == gym.id) ...[
      Card(
        color: AppColors.orangeSoft,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.home_work_rounded, color: AppColors.orange, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sua academia principal', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                    Text(
                      _primaryGymProgressLabel(appState.primaryGym!),
                      style: AppTypography.bodyMuted.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.block),
    ],
    Text('Planos na unidade', style: AppTypography.sectionTitle),
    const SizedBox(height: 6),
    if (connectSub != null && connectPlan != null)
      Text(
        'Planos liberados pelo seu tier ${connectPlan.name}. '
        'Cada card mostra as modalidades incluídas nesta unidade.',
        style: AppTypography.bodyMuted.copyWith(fontSize: 13),
      ),
    const SizedBox(height: AppSpacing.item),
    if (connectSub == null)
      _UnitPlansEmptyState(
        message: 'Vincule e ative um plano app para listar os planos compatíveis desta unidade.',
        actionLabel: 'Ir para Minha conta',
        onAction: () => openConnectPlanTab(context),
      )
    else if (allPlans.isEmpty)
      const _UnitPlansEmptyState(
        message: 'Esta unidade ainda não publicou planos mensais.',
      )
    else if (visiblePlans.isEmpty)
      const _UnitPlansEmptyState(
        message: 'Nenhum plano desta unidade está disponível no seu tier Movly atual.',
      )
    else
      ...visiblePlans.map(
        (plan) {
          final isActiveHere = hasGymSubHere && gymSub!.planId == plan.id;
          final isUserTier = plan.connectPlanId == connectSub.planId;
          final highlight = isActiveHere || isUserTier;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: highlight ? AppColors.orangeSoft : AppColors.card,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: isActiveHere || unitSubscribeBlock != null
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SubscriptionScreen(gym: gym),
                          ),
                        );
                      },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  plan.name,
                                  style: AppTypography.cardTitle.copyWith(fontSize: 15),
                                ),
                                if (isActiveHere)
                                  _UnitPlanBadge(
                                    label: 'Seu plano',
                                    foreground: AppColors.orangeDark,
                                    background: AppColors.orange.withValues(alpha: 0.15),
                                  )
                                else if (isUserTier)
                                  _UnitPlanBadge(
                                    label: 'Seu tier',
                                    foreground: AppColors.orangeDark,
                                    background: AppColors.orange.withValues(alpha: 0.15),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(plan.description, style: AppTypography.bodyMuted),
                            const SizedBox(height: 6),
                            Text(
                              'Modalidades incluídas',
                              style: AppTypography.label.copyWith(
                                color: AppColors.foregroundSecondary,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              plan.modalitiesLabel,
                              style: AppTypography.caption.copyWith(
                                color: AppColors.orangeDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isUserTier)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            plan.connectPlanId == connectSub.planId ? 'Incluído no Movly' : 'Tier inferior',
                            style: AppTypography.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            'Seu tier',
                            style: AppTypography.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.orangeDark,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ],
    const SizedBox(height: 80),
  ];
}

String _primaryGymProgressLabel(PrimaryGymChoice primary) => primary.switchProgressLabel;

class _UnitPlansEmptyState extends StatelessWidget {
  const _UnitPlansEmptyState({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center, style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _UnitPlanBadge extends StatelessWidget {
  const _UnitPlanBadge({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(label, style: AppTypography.label.copyWith(color: foreground, fontSize: 10)),
    );
  }
}

class GymEnrollmentInfoPill extends StatelessWidget {
  const GymEnrollmentInfoPill({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTypography.caption.copyWith(
              color: AppColors.foregroundSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class GymEnrollmentOptionCard extends StatelessWidget {
  const GymEnrollmentOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.orange.withValues(alpha: 0.25)),
                ),
                child: Icon(icon, size: 20, color: AppColors.orange),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTypography.bodyMuted),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.orange, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
