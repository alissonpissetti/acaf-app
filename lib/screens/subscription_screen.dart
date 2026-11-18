import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/connect_domain.dart';
import '../data/unit_subscription_plans.dart';
import '../models/gym.dart';
import '../models/primary_gym.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'purchase_success_screen.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, required this.gym});

  final Gym gym;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  SubscriptionPlan? _selected;

  int get _minCheckinsForSwitch => ConnectDomain.gymSwitchMinCheckinsAtUnitOrDefault;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final connectSub = appState.activeConnectSubscription;
    final connectPlan = connectPlanForSubscription(connectSub);
    final visiblePlans = unitPlansVisibleForUser(widget.gym.plans, connectSub?.planId);
    final subscribable = visiblePlans;
    final selected = _effectiveSelected(subscribable, connectSub?.planId);
    final selectedIsUserTier =
        selected != null && connectSub != null && selected.connectPlanId == connectSub.planId;
    final subscribeBlock = appState.unitGymSubscriptionBlockReason(gymId: widget.gym.id);
    final primary = appState.primaryGym;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Plano na unidade')),
      body: connectSub == null
          ? _NoEligibleBody(hasConnect: false, connectPlanName: null)
          : visiblePlans.isEmpty
              ? const _NoEligibleBody(
                  hasConnect: true,
                  connectPlanName: null,
                  emptyUnit: true,
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(widget.gym.name, style: AppTypography.sectionTitle.copyWith(fontSize: 20)),
                    const SizedBox(height: 8),
                    Text(
                      connectPlan != null
                          ? 'Escolha a oferta desta unidade no seu tier ${connectPlan.name}. '
                              'O valor já está no seu plano Movly — aqui você define modalidades e vínculo com a academia.'
                          : 'Planos configurados nesta unidade.',
                      style: AppTypography.bodyMuted,
                    ),
                    const SizedBox(height: 12),
                    if (subscribeBlock != null)
                      _UnitSubscribeBlockBanner(message: subscribeBlock)
                    else if (primary == null)
                      _SwitchDisclaimer(minCheckins: _minCheckinsForSwitch)
                    else if (primary.gymId == widget.gym.id)
                      _PrimarySwitchProgressBanner(primary: primary)
                    else
                      const SizedBox.shrink(),
                    const SizedBox(height: 24),
                    ...visiblePlans.map((plan) {
                      final userPlanId = connectSub.planId;
                      final isUserTier = plan.connectPlanId == userPlanId;
                      final isSelected = selected != null && plan.id == selected.id;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          color: isUserTier
                              ? AppColors.orangeSoft.withValues(alpha: 0.55)
                              : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isSelected ? AppColors.orange : Colors.transparent,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: InkWell(
                            onTap: () => setState(() => _selected = plan),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          plan.name,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (isUserTier)
                                        Text(
                                          'Seu tier Movly',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.orangeDark,
                                          ),
                                        )
                                      else
                                        Text(
                                          'Tier inferior',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(plan.description),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Modalidades incluídas: ${plan.modalitiesLabel}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.orangeDark,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ...plan.benefits.map(
                                    (b) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 18,
                                            color: AppColors.orange,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(child: Text(b)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
      bottomNavigationBar: subscribable.isEmpty || selected == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: subscribeBlock != null
                      ? null
                      : () => _confirm(context, selected, selectedIsUserTier),
                  child: Text(
                    selectedIsUserTier
                        ? 'Escolher esta unidade · ${selected.name}'
                        : 'Confirmar oferta · ${selected.name}',
                  ),
                ),
              ),
            ),
    );
  }

  SubscriptionPlan? _effectiveSelected(List<SubscriptionPlan> subscribable, String? userPlanId) {
    if (subscribable.isEmpty) return null;
    if (_selected != null && subscribable.any((p) => p.id == _selected!.id)) {
      return _selected;
    }
    if (userPlanId != null) {
      final userTier = subscribable.where((p) => p.connectPlanId == userPlanId).firstOrNull;
      if (userTier != null) return userTier;
    }
    return subscribable.first;
  }

  Future<void> _confirm(BuildContext context, SubscriptionPlan plan, bool isUserTier) async {
    final tierNote = isUserTier
        ? 'Sem cobrança adicional — já coberto pelo seu plano Movly.'
        : 'Oferta em tier inferior ao seu Movly atual, também sem nova assinatura aqui.';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar vínculo com a unidade'),
        content: Text(
          '${plan.name} em ${widget.gym.name}.\n\n'
          '${plan.modalitiesLabel}\n\n'
          '$tierNote\n\n'
          'Depois do primeiro check-in nesta unidade, será preciso registrar pelo menos '
          '$_minCheckinsForSwitch check-in${_minCheckinsForSwitch == 1 ? '' : 's'} aqui antes de escolher outra academia principal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Escolher unidade'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final error = await context.read<AppState>().tryAddGymSubscription(
          gym: widget.gym,
          plan: plan,
        );

    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => PurchaseSuccessScreen(
          gym: widget.gym,
          type: PurchaseType.subscription,
          planName: plan.name,
        ),
      ),
      (route) => route.isFirst,
    );
  }
}

class _UnitSubscribeBlockBanner extends StatelessWidget {
  const _UnitSubscribeBlockBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.orangeSoft.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.orangeDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _PrimarySwitchProgressBanner extends StatelessWidget {
  const _PrimarySwitchProgressBanner({required this.primary});

  final PrimaryGymChoice primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.home_work_rounded, size: 20, color: AppColors.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(primary.switchProgressLabel, style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _SwitchDisclaimer extends StatelessWidget {
  const _SwitchDisclaimer({required this.minCheckins});

  final int minCheckins;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Após escolher esta unidade e fazer o primeiro check-in, você só poderá trocar '
              'de academia principal depois de $minCheckins check-in${minCheckins == 1 ? '' : 's'} registrados aqui.',
              style: AppTypography.bodyMuted.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoEligibleBody extends StatelessWidget {
  const _NoEligibleBody({
    required this.hasConnect,
    this.connectPlanName,
    this.emptyUnit = false,
  });

  final bool hasConnect;
  final String? connectPlanName;
  final bool emptyUnit;

  @override
  Widget build(BuildContext context) {
    final message = !hasConnect
        ? 'Ative um plano Movly em Minha conta para escolher o plano desta unidade.'
        : emptyUnit
            ? 'Esta unidade ainda não publicou planos mensais.'
            : 'Não há planos nesta unidade compatíveis com ${connectPlanName ?? 'seu plano'}.';

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.info_outline_rounded, size: 48, color: AppColors.textMuted),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          if (!hasConnect) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                context.read<AppState>().openPlanTab();
                Navigator.of(context).pop();
              },
              child: const Text('Ir para Minha conta'),
            ),
          ],
        ],
      ),
    );
  }
}