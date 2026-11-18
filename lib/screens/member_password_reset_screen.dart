import 'package:flutter/material.dart';

import '../services/member_auth_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/payment_input_formatters.dart';
import '../widgets/connect_primary_button.dart';

enum _ResetChannel { sms, email }

class MemberPasswordResetScreen extends StatefulWidget {
  const MemberPasswordResetScreen({super.key});

  static Future<bool?> open(BuildContext context) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const MemberPasswordResetScreen()),
    );
  }

  @override
  State<MemberPasswordResetScreen> createState() => _MemberPasswordResetScreenState();
}

class _MemberPasswordResetScreenState extends State<MemberPasswordResetScreen> {
  final _api = MemberAuthApi();
  final _loginController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _ResetChannel _channel = _ResetChannel.sms;
  _ResetChannel? _codeSentVia;
  int _step = 1;
  bool _busy = false;
  bool _obscure = true;
  bool _obscureConfirm = true;
  String? _info;

  @override
  void dispose() {
    _loginController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String get _loginForApi {
    if (_channel == _ResetChannel.sms) {
      return paymentDigitsOnly(_loginController.text);
    }
    return _loginController.text.trim().toLowerCase();
  }

  bool _validateLoginField() {
    if (_channel == _ResetChannel.sms) {
      if (!isValidBrazilianMobile(_loginController.text)) {
        _toast('Informe o celular cadastrado com DDD (11 dígitos).');
        return false;
      }
      return true;
    }
    final email = _loginController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _toast('Informe o e-mail cadastrado na sua conta.');
      return false;
    }
    return true;
  }

  Future<bool> _requestCode({bool isResend = false}) async {
    if (!_validateLoginField()) return false;
    final login = _loginForApi;

    setState(() {
      _busy = true;
      if (!isResend) _info = null;
    });

    final result = await _api.requestPasswordReset(
      login: login,
      channel: _channel == _ResetChannel.sms ? 'sms' : 'email',
    );

    if (!mounted) return false;
    setState(() => _busy = false);

    if (!result.ok) {
      _toast(result.errorMessage ?? 'Não foi possível enviar o código.');
      return false;
    }

    if (result.delivered != true) {
      final hint = result.hint ??
          'Não foi possível confirmar o envio. Verifique se o dado é o mesmo do cadastro Movly.';
      _toast(hint);
      setState(() => _info = hint);
      return false;
    }

    setState(() {
      _info = result.message;
      _codeSentVia = _channel;
      _step = 2;
    });
    _flashCodeSent(isResend: isResend);
    return true;
  }

  void _onChannelChanged(_ResetChannel next) {
    if (next == _channel) return;
    setState(() {
      _channel = next;
      _loginController.clear();
      _codeController.clear();
      _info = _step == 2
          ? 'Trocou o canal. Informe o ${next == _ResetChannel.sms ? 'celular' : 'e-mail'} e toque em Reenviar código.'
          : null;
    });
  }

  Future<void> _resendCode() async {
    final ok = await _requestCode(isResend: true);
    if (!mounted || !ok) return;
    setState(() => _codeController.clear());
  }

  Future<void> _confirmReset() async {
    final code = _codeController.text.trim();
    final pass = _passwordController.text;
    final confirm = _confirmController.text;

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _toast('Informe o código de 6 dígitos.');
      return;
    }
    if (pass.length < 6) {
      _toast('Senha com ao menos 6 caracteres.');
      return;
    }
    if (pass != confirm) {
      _toast('As senhas não conferem.');
      return;
    }

    setState(() => _busy = true);

    final result = await _api.confirmPasswordReset(
      login: _loginForApi,
      channel: _channel == _ResetChannel.sms ? 'sms' : 'email',
      code: code,
      newPassword: pass,
    );

    if (!mounted) return;
    setState(() => _busy = false);

    if (!result.ok) {
      _toast(result.errorMessage ?? 'Não foi possível redefinir a senha.');
      return;
    }

    _toast(result.message ?? 'Senha alterada. Faça login com a nova senha.');
    Navigator.of(context).pop(true);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  void _flashCodeSent({required bool isResend}) {
    final via = _channel == _ResetChannel.sms ? 'SMS' : 'e-mail';
    final title = isResend ? 'Código reenviado' : 'Código solicitado';
    final body = isResend
        ? 'Enviamos um novo código por $via. Confira suas mensagens ou a caixa de entrada.'
        : 'Se os dados estiverem cadastrados, você receberá o código por $via em instantes.';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 4),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(body, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Recuperar senha')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 12, AppSpacing.pageX, 120),
        children: [
          Text(
            _step == 1
                ? 'Escolha SMS ou e-mail e informe o celular ou o e-mail cadastrado na sua conta Movly.'
                : 'Digite o código do canal selecionado abaixo. Não recebeu? Troque a aba (SMS/e-mail), informe o dado e reenvie.',
            style: AppTypography.bodyMuted,
          ),
          if (_info != null) ...[
            const SizedBox(height: AppSpacing.tight),
            Text(_info!, style: AppTypography.caption.copyWith(color: AppColors.success)),
          ],
          const SizedBox(height: AppSpacing.block),
          _ChannelSelector(
            channel: _channel,
            onChanged: _busy ? null : _onChannelChanged,
          ),
          if (_step == 2 && _codeSentVia != null && _codeSentVia != _channel) ...[
            const SizedBox(height: AppSpacing.tight),
            Text(
              'Você vai validar pelo ${_channel == _ResetChannel.sms ? 'SMS' : 'e-mail'} — use o código desse canal.',
              style: AppTypography.caption.copyWith(color: AppColors.foregroundSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.section),
          TextFormField(
            key: ValueKey(_channel),
            controller: _loginController,
            keyboardType: _channel == _ResetChannel.sms
                ? TextInputType.phone
                : TextInputType.emailAddress,
            autocorrect: false,
            textCapitalization: TextCapitalization.none,
            inputFormatters: _channel == _ResetChannel.sms
                ? const [BrazilianMobileInputFormatter()]
                : null,
            decoration: InputDecoration(
              labelText: _channel == _ResetChannel.sms ? 'Celular' : 'E-mail',
              hintText: _channel == _ResetChannel.sms ? '(11) 99999-9999' : 'seuemail@exemplo.com',
              prefixIcon: Icon(
                _channel == _ResetChannel.sms ? Icons.smartphone_rounded : Icons.alternate_email_rounded,
              ),
            ),
          ),
          if (_step == 2) ...[
            const SizedBox(height: AppSpacing.item),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busy ? null : _resendCode,
                icon: Icon(
                  _channel == _ResetChannel.sms ? Icons.sms_outlined : Icons.mail_outline_rounded,
                  size: 18,
                ),
                label: Text(_busy ? 'Enviando…' : 'Reenviar código por ${_channel == _ResetChannel.sms ? 'SMS' : 'e-mail'}'),
              ),
            ),
            const SizedBox(height: AppSpacing.tight),
            TextFormField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Código de 6 dígitos',
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Nova senha',
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.item),
            TextFormField(
              controller: _confirmController,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Confirmar nova senha',
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: ConnectStickyActions(
        children: [
          if (_step == 1)
            ConnectPrimaryButton(
              label: _busy ? 'Enviando…' : 'Enviar código',
              icon: _channel == _ResetChannel.sms ? Icons.sms_outlined : Icons.mail_outline_rounded,
              onPressed: _busy ? null : () => _requestCode(),
            )
          else ...[
            ConnectPrimaryButton(
              label: _busy ? 'Salvando…' : 'Redefinir senha',
              icon: Icons.lock_reset_rounded,
              onPressed: _busy ? null : _confirmReset,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _step = 1;
                        _codeSentVia = null;
                        _codeController.clear();
                      }),
              child: const Text('Voltar ao início'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChannelSelector extends StatelessWidget {
  const _ChannelSelector({required this.channel, required this.onChanged});

  final _ResetChannel channel;
  final ValueChanged<_ResetChannel>? onChanged;

  @override
  Widget build(BuildContext context) {
    final disabled = onChanged == null;
    return Semantics(
      label: 'Canal de envio do código',
      child: DecoratedBox(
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
              child: _ChannelTile(
                selected: channel == _ResetChannel.sms,
                icon: Icons.sms_outlined,
                label: 'SMS',
                onTap: disabled ? null : () => onChanged!(_ResetChannel.sms),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _ChannelTile(
                selected: channel == _ResetChannel.email,
                icon: Icons.mail_outline_rounded,
                label: 'E-mail',
                onTap: disabled ? null : () => onChanged!(_ResetChannel.email),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.selected,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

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
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(label, style: AppTypography.label.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}