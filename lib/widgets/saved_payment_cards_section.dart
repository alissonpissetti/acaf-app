import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_account.dart';
import '../screens/add_payment_card_screen.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/payment_input_formatters.dart';
import 'account_empty_panel.dart';

class SavedPaymentCardsSection extends StatelessWidget {
  const SavedPaymentCardsSection({
    super.key,
    required this.cards,
    this.billingCardLastFour,
    this.hasConnectSubscription = false,
  });

  final List<SavedPaymentCard> cards;
  final String? billingCardLastFour;
  final bool hasConnectSubscription;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return AccountEmptyPanel(
        icon: Icons.credit_card_outlined,
        message: 'Nenhum cartão cadastrado. Adicione um cartão para usar em diárias e na assinatura Movly.',
        actionLabel: 'Adicionar cartão',
        onAction: () async {
          await AddPaymentCardScreen.open(context);
        },
      );
    }

    final billingLastFour = billingCardLastFour;
    final hasSubscription = hasConnectSubscription;

    return Column(
      children: [
        ...cards.map((card) {
          final subscriptionCard = billingLastFour != null && card.lastFour == billingLastFour;
          final canUseForBilling = hasSubscription && !subscriptionCard;

          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.item),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.credit_card_rounded, color: AppColors.orange, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(card.brand, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                                  if (card.isDefault) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      'Principal',
                                      style: AppTypography.label.copyWith(color: AppColors.orangeDark),
                                    ),
                                  ],
                                ],
                              ),
                              Text(card.maskedNumber, style: AppTypography.bodyMuted),
                              Text(
                                '${card.holderName} · val. ${card.expiryLabel}',
                                style: AppTypography.caption,
                              ),
                              if (subscriptionCard)
                                Text(
                                  'Cobrado na mensalidade do plano',
                                  style: AppTypography.caption.copyWith(color: AppColors.orangeDark),
                                ),
                            ],
                          ),
                        ),
                        if (!card.isDefault)
                          IconButton(
                            tooltip: 'Definir como principal',
                            onPressed: () => _setPrincipal(context, card),
                            icon: const Icon(Icons.star_outline_rounded, size: 22),
                          ),
                        if (!subscriptionCard)
                          IconButton(
                            tooltip: 'Remover',
                            onPressed: () => _removeCard(context, card.id),
                            icon: Icon(Icons.delete_outline_rounded, color: AppColors.textMuted, size: 22),
                          ),
                      ],
                    ),
                    if (canUseForBilling)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => _useForSubscription(context, card),
                          child: const Text('Usar este cartão na mensalidade'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              final added = await AddPaymentCardScreen.open(context);
              if (added == true && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cartão salvo na carteira.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Adicionar cartão'),
          ),
        ),
      ],
    );
  }

  Future<void> _setPrincipal(BuildContext context, SavedPaymentCard card) async {
    final appState = context.read<AppState>();
    final error = await appState.trySetDefaultPaymentCard(card.id);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cartão principal atualizado.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _useForSubscription(BuildContext context, SavedPaymentCard card) async {
    final appState = context.read<AppState>();
    final billingLastFour = appState.activeConnectSubscription?.cardLastFour;
    final alreadyBilling = billingLastFour != null && billingLastFour == card.lastFour;
    final canOneTap = alreadyBilling || card.usedForSubscription || card.hasAsaasToken;

    String? cardNumber;
    String? cvv;
    if (!canOneTap) {
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _ConfirmSubscriptionCardSheet(
          card: card,
          onConfirm: (number, cvvValue) {
            cardNumber = number;
            cvv = cvvValue;
            Navigator.pop(ctx, true);
          },
        ),
      );
      if (confirmed != true || cardNumber == null || cvv == null) return;
    }

    final error = await appState.trySetDefaultPaymentCard(
      card.id,
      applyToSubscription: true,
      cardNumber: cardNumber,
      cvv: cvv,
    );
    if (!context.mounted) return;
    if (error != null && error != 'NEEDS_CARD_CONFIRM') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este cartão passará a ser debitado na mensalidade.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removeCard(BuildContext context, String cardId) async {
    final error = await context.read<AppState>().tryRemovePaymentCard(cardId);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
    }
  }
}

class _ConfirmSubscriptionCardSheet extends StatefulWidget {
  const _ConfirmSubscriptionCardSheet({required this.card, required this.onConfirm});

  final SavedPaymentCard card;
  final void Function(String number, String cvv) onConfirm;

  @override
  State<_ConfirmSubscriptionCardSheet> createState() => _ConfirmSubscriptionCardSheetState();
}

class _ConfirmSubscriptionCardSheetState extends State<_ConfirmSubscriptionCardSheet> {
  final _numberController = TextEditingController();
  final _cvvController = TextEditingController();

  @override
  void dispose() {
    _numberController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.pageX, 0, AppSpacing.pageX, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Usar este cartão na mensalidade', style: AppTypography.sectionTitle),
          const SizedBox(height: 6),
          Text(
            'O gateway precisa confirmar ${widget.card.brand} •••• ${widget.card.lastFour} '
            'para passar a debitar o plano Movly neste cartão.',
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: AppSpacing.block),
          TextFormField(
            controller: _numberController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Número do cartão'),
          ),
          const SizedBox(height: AppSpacing.item),
          TextFormField(
            controller: _cvvController,
            keyboardType: TextInputType.number,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'CVV'),
          ),
          const SizedBox(height: AppSpacing.section),
          FilledButton(
            onPressed: () {
              final digits = paymentDigitsOnly(_numberController.text);
              final cvv = _cvvController.text.trim();
              if (digits.length < 13 || cvv.length < 3) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe número e CVV válidos.')),
                );
                return;
              }
              if (!digits.endsWith(widget.card.lastFour)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('O número deve ser do mesmo cartão selecionado.')),
                );
                return;
              }
              widget.onConfirm(digits, cvv);
            },
            child: const Text('Confirmar para a mensalidade'),
          ),
        ],
      ),
    );
  }
}