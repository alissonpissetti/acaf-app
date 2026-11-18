import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/company_enrollment.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/connect_primary_button.dart';
import 'member_password_reset_screen.dart';
import 'member_signup_screen.dart';

enum _MemberAuthPath { existingAccount, newAccount }

class MemberLoginScreen extends StatefulWidget {
  const MemberLoginScreen({super.key, this.onSuccess});

  /// Chamado após login bem-sucedido (ex.: voltar ao checkout).
  final VoidCallback? onSuccess;

  static Future<bool?> open(BuildContext context, {VoidCallback? onSuccess}) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MemberLoginScreen(onSuccess: onSuccess),
      ),
    );
  }

  @override
  State<MemberLoginScreen> createState() => _MemberLoginScreenState();
}

class _MemberLoginScreenState extends State<MemberLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _obscure = true;
  _MemberAuthPath _path = _MemberAuthPath.existingAccount;

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final error = await context.read<AppState>().loginMember(
          login: _loginController.text.trim(),
          password: _passwordController.text,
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

  Future<void> _openSignup() async {
    final created = await MemberSignupScreen.open(context, onSuccess: widget.onSuccess);
    if (!mounted) return;
    if (created == true) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = context.watch<AppState>().companyEnrollment;
    final corporateFlow = enrollment != null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(corporateFlow ? 'Vincular à sua conta' : 'Entrar na conta'),
        centerTitle: false,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 12, AppSpacing.pageX, 120),
          children: [
            if (corporateFlow) ...[
              _CorporateEnrollmentHero(enrollment: enrollment),
              const SizedBox(height: AppSpacing.section),
            ],
            Text(
              corporateFlow
                  ? 'Para concluir a adesão do benefício, entre na sua conta Movly ou crie uma nova com os dados validados pelo RH.'
                  : 'Use o e-mail ou CPF cadastrado para acessar seu plano e preferências em qualquer aparelho.',
              style: AppTypography.bodyMuted,
            ),
            const SizedBox(height: AppSpacing.block),
            _AuthPathSelector(
              path: _path,
              onChanged: (path) => setState(() => _path = path),
              corporateFlow: corporateFlow,
            ),
            const SizedBox(height: AppSpacing.section),
            if (_path == _MemberAuthPath.existingAccount) ...[
              TextFormField(
                controller: _loginController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'E-mail ou CPF',
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Informe e-mail ou CPF.' : null,
              ),
              const SizedBox(height: AppSpacing.item),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submitting ? null : _submitLogin(),
                decoration: InputDecoration(
                  labelText: 'Senha',
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => v == null || v.length < 6 ? 'Senha com ao menos 6 caracteres.' : null,
              ),
              const SizedBox(height: AppSpacing.tight),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => MemberPasswordResetScreen.open(context),
                  child: const Text('Esqueci minha senha'),
                ),
              ),
            ] else ...[
              _NewAccountPitch(enrollment: enrollment),
            ],
          ],
        ),
      ),
      bottomNavigationBar: ConnectStickyActions(
        children: [
          if (_path == _MemberAuthPath.existingAccount)
            ConnectPrimaryButton(
              label: _submitting ? 'Entrando…' : 'Entrar',
              icon: Icons.login_rounded,
              onPressed: _submitting ? null : _submitLogin,
            )
          else
            ConnectPrimaryButton(
              label: 'Criar conta Movly',
              icon: Icons.person_add_rounded,
              onPressed: _submitting ? null : _openSignup,
            ),
        ],
      ),
    );
  }
}

class _AuthPathSelector extends StatelessWidget {
  const _AuthPathSelector({
    required this.path,
    required this.onChanged,
    required this.corporateFlow,
  });

  final _MemberAuthPath path;
  final ValueChanged<_MemberAuthPath> onChanged;
  final bool corporateFlow;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.purpleSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Expanded(
              child: _AuthPathTile(
                selected: path == _MemberAuthPath.existingAccount,
                icon: Icons.login_rounded,
                label: corporateFlow ? 'Já tenho conta' : 'Entrar',
                onTap: () => onChanged(_MemberAuthPath.existingAccount),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _AuthPathTile(
                selected: path == _MemberAuthPath.newAccount,
                icon: Icons.person_add_alt_1_rounded,
                label: corporateFlow ? 'Criar conta' : 'Nova conta',
                onTap: () => onChanged(_MemberAuthPath.newAccount),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthPathTile extends StatelessWidget {
  const _AuthPathTile({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimary : AppColors.foregroundSecondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.purpleSoft,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CorporateEnrollmentHero extends StatelessWidget {
  const _CorporateEnrollmentHero({required this.enrollment});

  final CompanyEnrollment enrollment;

  @override
  Widget build(BuildContext context) {
    final collaborator = enrollment.collaboratorLabel?.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.purpleSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.business_center_rounded, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Adesão corporativa',
                  style: AppTypography.label.copyWith(color: AppColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.tight),
          Text(
            'Vincule esta adesão à sua conta Movly para continuar com ${enrollment.companyName}.',
            style: AppTypography.body.copyWith(color: AppColors.foreground),
          ),
          if (collaborator != null && collaborator.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Colaborador: $collaborator',
              style: AppTypography.caption,
            ),
          ],
        ],
      ),
    );
  }
}

class _NewAccountPitch extends StatelessWidget {
  const _NewAccountPitch({this.enrollment});

  final CompanyEnrollment? enrollment;

  @override
  Widget build(BuildContext context) {
    final hasCorporate = enrollment != null;
    return Card(
      elevation: 0,
      color: AppColors.surfaceMuted,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Primeiro acesso no Movly?', style: AppTypography.sectionTitle.copyWith(fontSize: 16)),
            const SizedBox(height: AppSpacing.tight),
            Text(
              hasCorporate
                  ? 'Vamos criar sua conta com o CPF que você validou com o RH. Depois disso, você conclui o plano e o benefício fica no seu perfil.'
                  : 'Crie sua conta para guardar plano, academia principal e extrato — mesmo após reinstalar o app.',
              style: AppTypography.bodyMuted,
            ),
            if (hasCorporate && enrollment!.collaboratorEmail != null) ...[
              const SizedBox(height: AppSpacing.item),
              Text(
                'E-mail sugerido pelo RH: ${enrollment!.collaboratorEmail}',
                style: AppTypography.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }
}