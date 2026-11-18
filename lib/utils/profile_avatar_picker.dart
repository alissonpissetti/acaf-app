import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../screens/member_avatar_crop_screen.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum _ProfileAvatarChoice { remove }

class ProfileAvatarPicker {
  ProfileAvatarPicker._();

  static final _picker = ImagePicker();

  static Future<void> startFromAccount(BuildContext context) async {
    final appState = context.read<AppState>();
    final user = appState.memberUser;
    if (user == null) return;

    final hasAvatar = appState.hasMemberProfileAvatar;

    final choice = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Foto de perfil', style: AppTypography.sectionTitle),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
                title: const Text('Escolher da galeria'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded, color: AppColors.primary),
                title: const Text('Tirar foto'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              if (hasAvatar)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  title: const Text('Remover foto'),
                  onTap: () => Navigator.pop(ctx, _ProfileAvatarChoice.remove),
                ),
            ],
          ),
        ),
      ),
    );

    if (!context.mounted) return;
    if (choice == null) return;

    if (choice == _ProfileAvatarChoice.remove) {
      final syncWarning = await appState.clearMemberProfileAvatar();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(syncWarning ?? 'Foto de perfil removida.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (choice is! ImageSource) return;

    try {
      final file = await _picker.pickImage(source: choice, imageQuality: 92, maxWidth: 2048);
      if (file == null || !context.mounted) return;

      final bytes = await File(file.path).readAsBytes();
      if (!context.mounted) return;
      final cropped = await MemberAvatarCropScreen.open(context, Uint8List.fromList(bytes));
      if (cropped == null || !context.mounted) return;

      final syncWarning = await appState.saveMemberProfileAvatar(cropped);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(syncWarning ?? 'Foto de perfil atualizada.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível usar esta foto: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}