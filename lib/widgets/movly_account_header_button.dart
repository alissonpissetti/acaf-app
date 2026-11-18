import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/user_account_screen.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'member_profile_avatar.dart';

/// Botão de conta no topo das telas: foto/iniciais do membro ou ícone padrão.
class MovlyAccountHeaderButton extends StatelessWidget {
  const MovlyAccountHeaderButton({
    super.key,
    required this.backgroundColor,
    this.iconColor = AppColors.foreground,
    this.avatarRadius = 13,
    this.padding = 6,
  });

  final Color backgroundColor;
  final Color iconColor;
  final double avatarRadius;
  final double padding;

  factory MovlyAccountHeaderButton.onLime() {
    return MovlyAccountHeaderButton(
      backgroundColor: AppColors.onLime.withValues(alpha: 0.12),
      iconColor: AppColors.onLime,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showAvatar = context.select<AppState, bool>((s) => s.shouldShowProfileAvatarInHeader);
    final displayName = context.select<AppState, String>((s) => s.profileHeaderDisplayName);
    final avatarPath = context.select<AppState, String?>((s) => s.profileAvatarPath);
    final avatarUrl = context.select<AppState, String?>((s) => s.profileAvatarRemoteUrl);
    final avatarRevision = context.select<AppState, int>((s) => s.profileAvatarRevision);

    if (showAvatar && displayName.isNotEmpty) {
      return Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => UserAccountScreen.open(context),
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Tooltip(
              message: 'Minha conta',
              child: MemberProfileAvatar(
                key: ValueKey('$avatarPath-$avatarUrl-$avatarRevision'),
                displayName: displayName,
                imagePath: avatarPath,
                imageUrl: avatarUrl,
                imageRevision: avatarRevision,
                radius: avatarRadius,
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => UserAccountScreen.open(context),
        child: Padding(
          padding: EdgeInsets.all(padding + 4),
          child: Tooltip(
            message: 'Minha conta',
            child: Icon(Icons.person_outline_rounded, color: iconColor, size: 22),
          ),
        ),
      ),
    );
  }
}