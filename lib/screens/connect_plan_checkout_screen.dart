import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/connect_plans.dart';
import '../models/connect_product_plan.dart';
import '../models/user_account.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/credit_card_brand.dart';
import '../utils/payment_input_formatters.dart';
import '../widgets/connect_primary_button.dart';
import '../widgets/credit_card_number_field.dart';
import 'connect_plan_checkout_success_screen.dart';
import 'member_login_screen.dart';

enum _ConnectPlanCardMode { saved, newCard }

class ConnectPlanCheckoutScreen extends StatefulWidget {
  const ConnectPlanCheckoutScreen({super.key, required this.planId});

  final String planId;

  @override
  State<ConnectPlanCheckoutScreen> createState() => _ConnectPlanCheckoutScreenState();
}

class _ConnectPlanCheckoutScreenState extends State<ConnectPlanCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cpfController = TextEditingController();

  _ConnectPlanCardMode _cardMode = _ConnectPlanCardMode.newCard;
  String? _selectedCardId;
  bool _authorizeRecurring = false;
  bool _submitting = false;
  bool _loadingCards = false;
  CreditCardBrand _cardBrand = CreditCardBrand.unknown;

  ConnectProductPlan get _plan {
    return connectPlanById(widget.planId) ?? connectProductPlans.first;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapCheckout());
  }

  Future<void> _bootstrapCheckout() async {
    final app = context.read<AppState>();
    final user = app.memberUser;
    if (user != null) {
      final phone = user.mobilePhone?.replaceAll(RegExp(r'\D'), '') ?? '';
      if (phone.length >= 10) {
        _phoneController.text = phone;
      }
      final cpf = user.cpf?.replaceAll(RegExp(r'\D'), '') ?? '';
      if (cpf.length == 11) {
        _cpfController.text = cpf;
      }
    }

    if (!app.isLoggedIn) return;
    setState(() => _loadingCards = true);
    await app.ensureSavedPaymentMethodsLoaded();
    if (!mounted) return;
    final cards = app.savedCards;
    setState(() {
      _loadingCards = false;
      if (cards.isNotEmpty) {
        _cardMode = _ConnectPlanCardMode.saved;
        final preferred = cards.where((c) => c.isDefault).firstOrNull ?? cards.first;
        _selectedCardId = preferred.id;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _phoneController.dispose();
    _cpfController.dispose();
    super.dispose();
  }

  bool get _usingSavedCard =>
      _cardMode == _ConnectPlanCardMode.saved && _selectedCardId != null;

  @override
  Widget build(BuildContext context) {
    final enrollment = context.watch<AppState>().companyEnrollment;
    final savedCards = context.watch<AppState>().savedCards;
    final isLoggedIn = context.watch<AppState>().isLoggedIn;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Checkout'),
        centerTitle: false,
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 8, AppSpacing.pageX, 120),
          children: [
            Text('Pagamento recorrente', style: AppTypography.sectionTitle),
            const SizedBox(height: 6),
            Text(
              savedCards.isNotEmpty
                  ? 'Escolha um cartão salvo ou cadastre outro para débito automático mensal.'
                  : 'Cadastre seu cartão para débito automático mensal do plano app.',
              style: AppTypography.bodyMuted,
            ),
            const SizedBox(height: AppSpacing.block),
            _PlanSummaryCard(plan: _plan, companyName: enrollment?.companyName),
            const SizedBox(height: AppSpacing.section),
            Text('Cartão de crédito', style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.item),
            if (_loadingCards) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
              ),
            ] else if (isLoggedIn && savedCards.isNotEmpty) ...[
              ...savedCards.map(
                (card) => _SavedCardTile(
                  card: card,
                  selected: _usingSavedCard && _selectedCardId == card.id,
                  onTap: () => setState(() {
                    _cardMode = _ConnectPlanCardMode.saved;
                    _selectedCardId = card.id;
                  }),
                ),
              ),
              const SizedBox(height: AppSpacing.item),
              OutlinedButton.icon(
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                          _cardMode = _ConnectPlanCardMode.newCard;
                          _selectedCardId = null;
                        }),
                icon: const Icon(Icons.add_card_rounded, size: 20),
                label: const Text('Cadastrar outro cartão'),
              ),
              const SizedBox(height: AppSpacing.block),
            ],
            if (!_usingSavedCard) ...[
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: _fieldDecoration('Nome impresso no cartão'),
                validator: (v) {
                  if (v == null || v.trim().length < 3) {
                    return 'Informe o nome do titular';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.item),
              CreditCardNumberField(
                controller: _numberController,
                decoration: _fieldDecoration('Número do cartão', prefix: Icons.credit_card_rounded),
                onBrandChanged: (b) {
                  if (_cardBrand != b) setState(() => _cardBrand = b);
                },
              ),
              const SizedBox(height: AppSpacing.item),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _expiryController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                        _ExpiryFormatter(),
                      ],
                      decoration: _fieldDecoration('Validade (MM/AA)'),
                      validator: (v) {
                        final d = paymentDigitsOnly(v);
                        if (d.length != 4) return 'MM/AA';
                        final month = int.tryParse(d.substring(0, 2));
                        if (month == null || month < 1 || month > 12) return 'Mês inválido';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.item),
                  Expanded(
                    child: TextFormField(
                      controller: _cvvController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(specForBrand(_cardBrand).cvvLength),
                      ],
                      decoration: _fieldDecoration('CVV'),
                      validator: (v) {
                        final need = specForBrand(_cardBrand).cvvLength;
                        if (v == null || v.length < need) return 'CVV inválido';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.section),
            Text('Dados do titular', style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: const [BrazilianMobileInputFormatter()],
              decoration: _fieldDecoration('Celular (DDD + número)', prefix: Icons.smartphone_rounded),
              validator: (v) {
                if (!isValidBrazilianMobile(v)) {
                  return 'Informe um celular válido com DDD';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _cpfController,
              keyboardType: TextInputType.number,
              inputFormatters: const [CpfInputFormatter()],
              decoration: _fieldDecoration('CPF do titular'),
              validator: (v) {
                final digits = paymentDigitsOnly(v);
                if (digits.length != 11) return 'Informe o CPF com 11 dígitos';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.block),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cobrança mensal', style: AppTypography.caption.copyWith(color: AppColors.foreground)),
                  const SizedBox(height: 8),
                  Text(
                    'Serão debitados R\$ ${_plan.pricePerMonth.toStringAsFixed(2)} por mês até você cancelar. '
                    'A primeira cobrança ocorre hoje; as próximas no mesmo dia de cada mês.',
                    style: AppTypography.bodyMuted.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.item),
            CheckboxListTile(
              value: _authorizeRecurring,
              onChanged: _submitting ? null : (v) => setState(() => _authorizeRecurring = v ?? false),
              activeColor: AppColors.orange,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                _usingSavedCard
                    ? 'Autorizo o débito recorrente mensal no cartão selecionado, conforme o plano escolhido.'
                    : 'Autorizo o débito recorrente mensal no cartão acima, conforme o plano escolhido.',
                style: AppTypography.bodyMuted.copyWith(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ConnectStickyActions(
        children: [
          ConnectPrimaryButton(
            label: _submitting
                ? (_usingSavedCard ? 'Assinando…' : 'Cadastrando cartão…')
                : (_usingSavedCard ? 'Assinar com cartão salvo' : 'Cadastrar cartão e assinar'),
            icon: Icons.lock_rounded,
            onPressed: _submitting || !_authorizeRecurring ? null : () => _submit(context),
          ),
          if (!_authorizeRecurring)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Marque a autorização de débito recorrente para continuar.',
                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String label, {IconData? prefix}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: prefix != null ? Icon(prefix, color: AppColors.textMuted, size: 22) : null,
      filled: true,
      fillColor: AppColors.surfaceMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
      ),
    );
  }

  Future<void> _submit(BuildContext context) async {
    if (!_usingSavedCard && !_formKey.currentState!.validate()) return;
    if (_usingSavedCard) {
      final phone = paymentDigitsOnly(_phoneController.text);
      final cpf = paymentDigitsOnly(_cpfController.text);
      if (!isValidBrazilianMobile(phone)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe um celular válido com DDD.')),
        );
        return;
      }
      if (cpf.length != 11) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe o CPF com 11 dígitos.')),
        );
        return;
      }
    }

    final appState = context.read<AppState>();
    if (!appState.isLoggedIn) {
      final ok = await MemberLoginScreen.open(context);
      if (ok != true || !context.mounted) return;
      await appState.ensureSavedPaymentMethodsLoaded();
      if (!context.mounted) return;
      final cards = appState.savedCards;
      if (cards.isNotEmpty && _cardMode == _ConnectPlanCardMode.newCard) {
        setState(() {
          _cardMode = _ConnectPlanCardMode.saved;
          _selectedCardId = cards.where((c) => c.isDefault).firstOrNull?.id ?? cards.first.id;
        });
      }
    }

    setState(() => _submitting = true);

    final appStateForSubmit = context.read<AppState>();
    if (_usingSavedCard) {
      await appStateForSubmit.ensureSavedPaymentMethodsLoaded();
      if (!context.mounted) return;
    }

    final savedId = _usingSavedCard ? _selectedCardId : null;
    SavedPaymentCard? savedCard;
    if (savedId != null) {
      savedCard = appStateForSubmit.savedCards.where((c) => c.id == savedId).firstOrNull;
      if (savedCard == null) {
        final cards = appStateForSubmit.savedCards;
        if (cards.length == 1) {
          savedCard = cards.first;
        }
      }
    }

    final digits = paymentDigitsOnly(_numberController.text);
    final brand = savedCard != null ? savedCard.brand : inferCardBrand(digits);

    final error = await context.read<AppState>().activateConnectPlan(
          planId: _plan.id,
          savedPaymentMethodId: savedId,
          cardNumber: savedId == null ? digits : null,
          cardHolderName: savedId == null ? _nameController.text.trim() : null,
          expiryLabel: savedId == null ? _expiryController.text.trim() : null,
          cvv: savedId == null ? _cvvController.text.trim() : null,
          holderCpf: paymentDigitsOnly(_cpfController.text),
          holderPhone: paymentDigitsOnly(_phoneController.text),
        );

    if (!context.mounted) return;
    setState(() => _submitting = false);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
        ),
      );
      return;
    }

    final lastFour = savedCard?.lastFour ??
        (digits.length >= 4 ? digits.substring(digits.length - 4) : digits);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ConnectPlanCheckoutSuccessScreen(plan: _plan, cardBrand: brand, cardLastFour: lastFour),
      ),
    );
  }
}

class _SavedCardTile extends StatelessWidget {
  const _SavedCardTile({
    required this.card,
    required this.selected,
    required this.onTap,
  });

  final SavedPaymentCard card;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.orange : AppColors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? AppColors.orange : AppColors.textMuted,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${card.brand} · ${card.maskedNumber}', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                      Text('${card.holderName} · val. ${card.expiryLabel}', style: AppTypography.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanSummaryCard extends StatelessWidget {
  const _PlanSummaryCard({required this.plan, this.companyName});

  final ConnectProductPlan plan;
  final String? companyName;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(plan.name, style: AppTypography.cardTitle.copyWith(fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              'R\$ ${plan.pricePerMonth.toStringAsFixed(2)}/mês',
              style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.orange),
            ),
            const SizedBox(height: 8),
            Text('1 check-in por dia na sua academia escolhida', style: AppTypography.bodyMuted.copyWith(fontSize: 13)),
            const SizedBox(height: 4),
            Text(
              'Modalidades conforme configuração de cada unidade visitada.',
              style: AppTypography.bodyMuted.copyWith(fontSize: 13),
            ),
            if (companyName != null) ...[
              const SizedBox(height: 8),
              Text('Empresa: $companyName', style: AppTypography.caption),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }
    if (digits.length <= 2) {
      return TextEditingValue(text: digits, selection: TextSelection.collapsed(offset: digits.length));
    }
    final text = '${digits.substring(0, 2)}/${digits.substring(2)}';
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}