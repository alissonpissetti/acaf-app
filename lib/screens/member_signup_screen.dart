import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/payment_input_formatters.dart';
import '../widgets/connect_primary_button.dart';

class MemberSignupScreen extends StatefulWidget {
  const MemberSignupScreen({super.key, this.onSuccess});

  final VoidCallback? onSuccess;

  static Future<bool?> open(BuildContext context, {VoidCallback? onSuccess}) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MemberSignupScreen(onSuccess: onSuccess),
      ),
    );
  }

  @override
  State<MemberSignupScreen> createState() => _MemberSignupScreenState();
}

class _MemberSignupScreenState extends State<MemberSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _cpfController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _obscure = true;

  bool _corporateFlow = false;
  bool _lockName = false;
  bool _lockEmail = false;
  bool _lockCpf = false;
  bool _prefillDone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefillDone) return;
    _prefillDone = true;
    final enrollment = context.read<AppState>().companyEnrollment;
    final cpfDigits = enrollment?.collaboratorCpf;
    if (cpfDigits != null && cpfDigits.length == 11) {
      _corporateFlow = true;
      _lockCpf = true;
      _cpfController.text = _formatCpfDisplay(cpfDigits);
    }
    final name = enrollment?.collaboratorLabel?.trim();
    if (name != null && name.isNotEmpty) {
      _corporateFlow = true;
      _nameController.text = name;
      _lockName = true;
    }
    final email = enrollment?.collaboratorEmail?.trim();
    if (email != null && email.contains('@')) {
      _corporateFlow = true;
      _emailController.text = email;
      _lockEmail = true;
    }
  }

  String _formatCpfDisplay(String digits) {
    if (digits.length != 11) return digits;
    return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.${digits.substring(6, 9)}-${digits.substring(9)}';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _cpfController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final error = await context.read<AppState>().signupMember(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          cpf: paymentDigitsOnly(_cpfController.text),
          mobilePhone: paymentDigitsOnly(_phoneController.text),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    widget.onSuccess?.call();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(_corporateFlow ? 'Criar conta e vincular adesão' : 'Criar conta Movly'),
        centerTitle: false,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 12, AppSpacing.pageX, 120),
          children: [
            if (_corporateFlow) ...[
              _CorporateSignupHero(
                companyName: context.watch<AppState>().companyEnrollment?.companyName ?? 'sua empresa',
              ),
              const SizedBox(height: AppSpacing.section),
            ],
            Text(
              _corporateFlow
                  ? 'Use o mesmo CPF validado com o RH. Nome e e-mail vêm do cadastro corporativo quando disponíveis — a adesão será vinculada a esta conta.'
                  : 'Sua conta guarda plano, academia principal e extrato — mesmo depois de reinstalar o app.',
              style: AppTypography.bodyMuted,
            ),
            const SizedBox(height: AppSpacing.tight),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: AppColors.primary,
                ),
                child: const Text('Já tenho conta — entrar'),
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              readOnly: _lockName,
              enableInteractiveSelection: !_lockName,
              decoration: InputDecoration(
                labelText: 'Nome completo',
                suffixIcon: _lockName ? const Icon(Icons.lock_outline_rounded, size: 20) : null,
              ),
              validator: (v) {
                final parts = (v ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
                if (parts.length < 2) return 'Informe nome e sobrenome.';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              readOnly: _lockEmail,
              enableInteractiveSelection: !_lockEmail,
              decoration: InputDecoration(
                labelText: 'E-mail',
                suffixIcon: _lockEmail ? const Icon(Icons.lock_outline_rounded, size: 20) : null,
              ),
              validator: (v) => v == null || !v.contains('@') ? 'E-mail inválido.' : null,
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _cpfController,
              keyboardType: TextInputType.number,
              readOnly: _lockCpf,
              enableInteractiveSelection: !_lockCpf,
              inputFormatters: [
                if (!_lockCpf) FilteringTextInputFormatter.digitsOnly,
                CpfInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: _corporateFlow ? 'CPF' : 'CPF (opcional)',
                suffixIcon: _lockCpf ? const Icon(Icons.lock_outline_rounded, size: 20) : null,
              ),
              validator: (v) {
                final digits = paymentDigitsOnly(v ?? '');
                if (_corporateFlow) {
                  if (digits.length != 11) return 'Informe o CPF validado com o RH.';
                  return null;
                }
                if (digits.isNotEmpty && digits.length != 11) return 'Informe o CPF com 11 dígitos.';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
              decoration: const InputDecoration(labelText: 'Celular com DDD (opcional)'),
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Senha',
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => v == null || v.length < 6 ? 'Senha com ao menos 6 caracteres.' : null,
            ),
          ],
        ),
      ),
      bottomNavigationBar: ConnectStickyActions(
        children: [
          ConnectPrimaryButton(
            label: _submitting ? 'Criando conta…' : 'Criar conta',
            icon: Icons.person_add_rounded,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _CorporateSignupHero extends StatelessWidget {
  const _CorporateSignupHero({required this.companyName});

  final String companyName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.purpleSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.link_rounded, color: AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Ao criar a conta, vinculamos sua adesão de $companyName para você concluir o plano.',
              style: AppTypography.body.copyWith(color: AppColors.foreground),
            ),
          ),
        ],
      ),
    );
  }
}