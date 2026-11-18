import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/credit_card_brand.dart';
import '../utils/payment_input_formatters.dart';
import '../widgets/connect_primary_button.dart';
import '../widgets/credit_card_number_field.dart';

class AddPaymentCardScreen extends StatefulWidget {
  const AddPaymentCardScreen({super.key});

  static Future<bool?> open(BuildContext context) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const AddPaymentCardScreen()),
    );
  }

  @override
  State<AddPaymentCardScreen> createState() => _AddPaymentCardScreenState();
}

class _AddPaymentCardScreenState extends State<AddPaymentCardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  final _cpfController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _useForSubscription = true;
  bool _submitting = false;
  CreditCardBrand _cardBrand = CreditCardBrand.unknown;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    _useForSubscription = appState.activeConnectSubscription != null;
    final cpf = appState.memberUser?.cpf;
    if (cpf != null && cpf.isNotEmpty) {
      _cpfController.text = cpf;
    }
    final phone = appState.memberUser?.mobilePhone;
    if (phone != null && phone.isNotEmpty) {
      _phoneController.text = phone;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _cpfController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasSubscription = context.watch<AppState>().activeConnectSubscription != null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Adicionar cartão'),
        centerTitle: false,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 8, AppSpacing.pageX, 120),
          children: [
            Text('Novo cartão de crédito', style: AppTypography.sectionTitle),
            const SizedBox(height: 6),
            Text(
              hasSubscription
                  ? 'Salve um cartão na carteira. Você pode usá-lo na cobrança mensal do plano Movly.'
                  : 'O cartão fica salvo para diárias e para quando você ativar um plano Movly.',
              style: AppTypography.bodyMuted,
            ),
            const SizedBox(height: AppSpacing.block),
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
                const SizedBox(width: 12),
                SizedBox(
                  width: 110,
                  child: TextFormField(
                    controller: _cvvController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: _fieldDecoration('CVV'),
                    validator: (v) {
                      final d = paymentDigitsOnly(v);
                      if (d.length < 3) return 'CVV';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            if (hasSubscription) ...[
              const SizedBox(height: AppSpacing.section),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _useForSubscription,
                onChanged: (v) => setState(() => _useForSubscription = v),
                title: const Text('Usar este cartão na mensalidade'),
                subtitle: const Text(
                  'Debita o plano Movly neste cartão. Depois, basta um toque para manter a cobrança nele.',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.section),
            Text('Dados de cobrança', style: AppTypography.sectionTitle.copyWith(fontSize: 14)),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _cpfController,
              keyboardType: TextInputType.number,
              inputFormatters: const [CpfInputFormatter()],
              decoration: _fieldDecoration('CPF do titular'),
              validator: (v) {
                final digits = paymentDigitsOnly(v);
                if (digits.length != 11) return 'CPF inválido';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: const [BrazilianMobileInputFormatter()],
              decoration: _fieldDecoration('Celular com DDD'),
              validator: (v) {
                if (!isValidBrazilianMobile(v)) return 'Celular inválido';
                return null;
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 8, AppSpacing.pageX, 12),
          child: ConnectPrimaryButton(
            label: _submitting ? 'Salvando…' : 'Salvar cartão',
            onPressed: _submitting ? null : _submit,
          ),
        ),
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final digits = paymentDigitsOnly(_numberController.text);
    final brand = inferCardBrand(digits);

    final error = await context.read<AppState>().tryAddPaymentCard(
          cardNumber: digits,
          cardHolderName: _nameController.text.trim(),
          expiryLabel: _expiryController.text.trim(),
          cvv: _cvvController.text.trim(),
          brand: brand,
          useForSubscription: _useForSubscription,
          holderCpf: paymentDigitsOnly(_cpfController.text),
          holderPhone: paymentDigitsOnly(_phoneController.text),
        );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
      return;
    }

    Navigator.of(context).pop(true);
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