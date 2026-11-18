# Simulador iOS / Android — usuário novo (onboarding zerado)

## No app (recomendado em debug)

1. Rode com `flutter run` (modo debug).
2. Abra **Minha conta**.
3. Na seção **Desenvolvedor**, toque em **Limpar dados locais**.

Isso remove:

- `connect_session_v1` e legado em SharedPreferences
- Código corporativo pendente (`pending_company_code_v1`, modal de entrada)
- Token JWT do associado (`movly_member_access_token_v1` no Keychain/secure storage)
- Sessão biométrica e preferência de desbloqueio
- Demais chaves em SharedPreferences / secure storage (`deleteAll` no wipe completo)

## Apagar só o simulador iOS

```bash
# Listar dispositivos
xcrun simctl list devices available

# Apagar um simulador específico (substitua o UDID)
xcrun simctl erase <UDID>

# Ou apagar o bootado
xcrun simctl erase booted
```

Depois rode de novo:

```bash
cd acaf-app
flutter run
```

## Android emulator

No AVD Manager: **Wipe Data**, ou:

```bash
adb -e emu kill
# em seguida inicie o emulador de novo com wipe pelo Android Studio
```

## Hot reload não basta

SharedPreferences e secure storage persistem entre hot reloads. Use o botão dev, `simctl erase` ou reinstale o app (`flutter run` após erase).