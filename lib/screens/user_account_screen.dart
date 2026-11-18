import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/company_enrollment.dart';
import '../models/connect_product_plan.dart';
import '../models/gym.dart';
import '../models/primary_gym.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/account_empty_panel.dart';
import '../widgets/biometric_settings_tile.dart';
import '../widgets/billing_statement_section.dart';
import '../widgets/check_in_history_section.dart';
import '../widgets/connect_bottom_nav.dart';
import '../widgets/movly_tab_header.dart';
import '../widgets/connect_primary_button.dart';
import '../widgets/saved_payment_cards_section.dart';
import '../widgets/subscribed_plan_overview_card.dart';
import '../widgets/member_profile_avatar.dart';
import '../utils/profile_avatar_picker.dart';
import 'connect_plan_checkout_screen.dart';
import 'member_login_screen.dart';
import 'daily_pass_qr_screen.dart';
import 'my_reservations_screen.dart';

class UserAccountScreen extends StatefulWidget {
  const UserAccountScreen({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const UserAccountScreen()),
    );
  }

  @override
  State<UserAccountScreen> createState() => _UserAccountScreenState();
}

class _UserAccountScreenState extends State<UserAccountScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<AppState>().refreshConnectBillingStatement());
    });
  }

  Future<void> _refreshAccountData() async {
    await context.read<AppState>().refreshConnectProfile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MovlyTabHeader(
            title: 'Minha conta',
            subtitle: 'Carteira, cartões, extrato e plano aderido.',
            trailing: _AccountHeaderClose(),
          ),
          Expanded(
            child: Consumer<AppState>(
              builder: (context, appState, _) {
                return RefreshIndicator(
                  color: AppColors.orange,
                  onRefresh: _refreshAccountData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: ConnectBottomNav.listPadding(context, top: 8),
                    children: [
                    _AccountIdentitySection(appState: appState),
                    const SizedBox(height: AppSpacing.section),
                    _ProfileSummary(
                      enrollment: appState.companyEnrollment,
                      avatarPath: appState.profileAvatarPath,
                      avatarUrl: appState.profileAvatarRemoteUrl,
                      avatarRevision: appState.profileAvatarRevision,
                      memberName: appState.memberUser?.name,
                    ),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Segurança'),
                    const SizedBox(height: AppSpacing.item),
                    const BiometricSettingsTile(),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Plano aderido'),
                    const SizedBox(height: AppSpacing.item),
                    _SubscribedPlanSection(
                      connect: appState.activeConnectSubscription,
                      gymSub: appState.activeGymSubscription,
                      pendingPlanId: appState.hasConnectPlanPendingCheckout
                          ? appState.selectedConnectPlanId
                          : null,
                    ),
                    if (appState.primaryGym != null) ...[
                      const SizedBox(height: AppSpacing.section),
                      _SectionTitle('Academia principal'),
                      const SizedBox(height: AppSpacing.item),
                      _PrimaryGymSection(primary: appState.primaryGym!),
                    ],
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Histórico de check-ins'),
                    const SizedBox(height: AppSpacing.item),
                    CheckInHistorySection(items: appState.checkInHistory),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Carteira'),
                    const SizedBox(height: AppSpacing.item),
                    _WalletSection(items: appState.wallet),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Cartões cadastrados'),
                    const SizedBox(height: AppSpacing.item),
                    SavedPaymentCardsSection(
                      cards: appState.savedCards,
                      billingCardLastFour: appState.activeConnectSubscription?.cardLastFour,
                      hasConnectSubscription: appState.activeConnectSubscription != null,
                    ),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Extrato financeiro'),
                    const SizedBox(height: AppSpacing.item),
                    BillingStatementSection(entries: appState.billingEntries),
                    const SizedBox(height: AppSpacing.section),
                    _SectionTitle('Reservas de aula'),
                    const SizedBox(height: AppSpacing.item),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_available_rounded, color: AppColors.orange),
                        title: const Text('Minhas reservas'),
                        subtitle: const Text('Horários reservados em modalidades com agenda'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => MyReservationsScreen.open(context),
                      ),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: AppSpacing.section),
                      _SectionTitle('Desenvolvedor'),
                      const SizedBox(height: AppSpacing.item),
                      const _DevResetLocalDataTile(),
                    ],
                    const SizedBox(height: AppSpacing.section),
                  ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DevResetLocalDataTile extends StatelessWidget {
  const _DevResetLocalDataTile();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surfaceMuted,
      child: ListTile(
        leading: const Icon(Icons.delete_sweep_rounded, color: AppColors.error),
        title: const Text('Limpar dados locais'),
        subtitle: const Text(
          'Apaga SharedPreferences, secure storage e cache de onboarding. '
          'Somente em debug — simula usuário novo no simulador.',
        ),
        onTap: () async {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Zerar dados do app?'),
              content: const Text(
                'Você perderá sessão, código corporativo pendente, plano em cache '
                'e preferências locais neste dispositivo.',
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Limpar tudo')),
              ],
            ),
          );
          if (confirm != true || !context.mounted) return;
          await context.read<AppState>().clearLocalSession(devSimulatorFullWipe: true);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Dados locais apagados. O app está como um usuário novo.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );
  }
}

class _AccountHeaderClose extends StatelessWidget {
  const _AccountHeaderClose();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceMuted,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).pop(),
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Icon(Icons.close_rounded, color: AppColors.foreground, size: 22),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTypography.sectionTitle);
  }
}

class _AccountIdentitySection extends StatelessWidget {
  const _AccountIdentitySection({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final user = appState.memberUser;
    if (user == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Conta Movly', style: AppTypography.cardTitle.copyWith(fontSize: 15)),
              const SizedBox(height: 6),
              Text(
                'Entre ou crie uma conta para manter plano, academia principal e extrato sincronizados.',
                style: AppTypography.bodyMuted,
              ),
              const SizedBox(height: 12),
              ConnectPrimaryButton(
                label: 'Entrar ou criar conta',
                icon: Icons.login_rounded,
                onPressed: () => MemberLoginScreen.open(context),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: ListTile(
        leading: MemberProfileAvatar(
          displayName: user.name,
          imagePath: appState.profileAvatarPath,
          imageUrl: appState.profileAvatarRemoteUrl,
          imageRevision: appState.profileAvatarRevision,
          radius: 24,
          showEditHint: true,
          onTap: () => ProfileAvatarPicker.startFromAccount(context),
        ),
        title: Text(user.name, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
        subtitle: Text(
          '${user.email}\nToque na foto para alterar',
          style: AppTypography.caption,
        ),
        isThreeLine: true,
        trailing: TextButton(
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Sair da conta?'),
                content: const Text(
                  'Seu plano continua ativo no servidor. Você pode entrar de novo a qualquer momento.',
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sair')),
                ],
              ),
            );
            if (confirm == true && context.mounted) {
              await context.read<AppState>().logoutMember();
            }
          },
          child: const Text('Sair'),
        ),
      ),
    );
  }

}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({
    required this.enrollment,
    required this.avatarPath,
    required this.avatarUrl,
    required this.avatarRevision,
    required this.memberName,
  });

  final CompanyEnrollment? enrollment;
  final String? avatarPath;
  final String? avatarUrl;
  final int avatarRevision;
  final String? memberName;

  @override
  Widget build(BuildContext context) {
    final label = enrollment?.collaboratorLabel ?? 'Colaborador';
    final company = enrollment?.companyName ?? 'Empresa não vinculada';
    final code = enrollment?.code;
    final avatarName = memberName ?? label;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            MemberProfileAvatar(
              displayName: avatarName,
              imagePath: avatarPath,
              imageUrl: avatarUrl,
              imageRevision: avatarRevision,
              radius: 26,
              onTap: memberName != null ? () => ProfileAvatarPicker.startFromAccount(context) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                  Text(company, style: AppTypography.bodyMuted),
                  if (code != null) Text('Código $code', style: AppTypography.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

}

class _PrimaryGymSection extends StatelessWidget {
  const _PrimaryGymSection({required this.primary});

  final PrimaryGymChoice primary;

  @override
  Widget build(BuildContext context) {
    final status = primary.switchProgressLabel;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.home_work_rounded, color: AppColors.orange, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(primary.gymName, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(status, style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubscribedPlanSection extends StatelessWidget {
  const _SubscribedPlanSection({
    required this.connect,
    required this.gymSub,
    this.pendingPlanId,
  });

  final ActiveConnectSubscription? connect;
  final ActiveGymSubscription? gymSub;
  final String? pendingPlanId;

  @override
  Widget build(BuildContext context) {
    if (connect == null && gymSub == null && pendingPlanId == null) {
      return AccountEmptyPanel(
        icon: Icons.workspace_premium_outlined,
        message: 'Nenhum plano ativo. Escolha um plano app em Minha conta.',
        actionLabel: 'Ir para Minha conta',
        onAction: () {
          context.read<AppState>().openPlanTab();
          Navigator.of(context).popUntil((r) => r.isFirst);
        },
      );
    }

    return Column(
      children: [
        if (connect != null || gymSub != null)
          SubscribedPlanOverviewCard(
            connect: connect,
            gymSub: gymSub,
            onChangePlan: connect != null
                ? () {
                    context.read<AppState>().openPlanTab();
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  }
                : null,
          ),
        if (pendingPlanId != null && connect == null) ...[
          Card(
            color: AppColors.surfaceMuted,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Checkout pendente', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    'Plano selecionado aguardando cadastro do cartão.',
                    style: AppTypography.bodyMuted,
                  ),
                  const SizedBox(height: 10),
                  ConnectPrimaryButton(
                    label: 'Continuar checkout',
                    icon: Icons.credit_card_rounded,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ConnectPlanCheckoutScreen(planId: pendingPlanId!),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _WalletSection extends StatelessWidget {
  const _WalletSection({required this.items});

  final List<WalletItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const AccountEmptyPanel(
        icon: Icons.account_balance_wallet_outlined,
        message: 'Sua carteira lista assinaturas de unidade e diárias compradas no app.',
      );
    }

    return Column(
      children: items.map((item) {
        final isDaily = item.type == PurchaseType.dailyPass;
        final canOpenQr = isDaily && item.isActiveDailyPass && item.checkInCode != null;

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.item),
          child: Card(
            child: ListTile(
              onTap: canOpenQr ? () => DailyPassQrScreen.open(context, item.id) : null,
              leading: Icon(
                isDaily ? Icons.qr_code_2_rounded : Icons.fitness_center_rounded,
                color: AppColors.orange,
              ),
              title: Text(item.title, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
              subtitle: Text(
                '${item.gym.name}\n${_formatDate(item.purchasedAt)}'
                '${item.validUntil != null ? ' · válido até ${_formatDate(item.validUntil!)}' : ''}'
                '${canOpenQr ? '\nToque para abrir o QR de check-in' : ''}'
                '${!canOpenQr && item.checkInCode != null ? '\nCódigo ${item.checkInCode}' : ''}',
                style: AppTypography.bodyMuted.copyWith(fontSize: 12),
              ),
              isThreeLine: true,
              trailing: canOpenQr
                  ? const Icon(Icons.chevron_right_rounded, color: AppColors.orange)
                  : null,
            ),
          ),
        );
      }).toList(),
    );
  }
}

String _formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
