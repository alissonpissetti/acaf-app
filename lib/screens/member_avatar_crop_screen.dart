import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/connect_primary_button.dart';

/// Recorte circular com pan/zoom antes de salvar o avatar.
class MemberAvatarCropScreen extends StatefulWidget {
  const MemberAvatarCropScreen({super.key, required this.imageBytes});

  final Uint8List imageBytes;

  static Future<Uint8List?> open(BuildContext context, Uint8List imageBytes) {
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        fullscreenDialog: true,
        builder: (_) => MemberAvatarCropScreen(imageBytes: imageBytes),
      ),
    );
  }

  @override
  State<MemberAvatarCropScreen> createState() => _MemberAvatarCropScreenState();
}

class _MemberAvatarCropScreenState extends State<MemberAvatarCropScreen> {
  final _cropController = CropController();
  var _cropping = false;
  CropStatus _cropStatus = CropStatus.loading;

  bool get _canConfirmCrop => !_cropping && _cropStatus == CropStatus.ready;

  void _onCropped(CropResult result) {
    if (!mounted) return;
    switch (result) {
      case CropSuccess(:final croppedImage):
        setState(() => _cropping = false);
        Navigator.pop(context, croppedImage);
      case CropFailure(:final cause):
        setState(() => _cropping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível recortar a foto: $cause'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _confirmCrop() {
    if (!_canConfirmCrop) return;
    setState(() => _cropping = true);
    _cropController.cropCircle();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.movlyPurpleDeep,
      appBar: AppBar(
        backgroundColor: AppColors.movlyPurpleDeep,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Ajustar foto', style: AppTypography.cardTitle.copyWith(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: _cropping ? null : () => Navigator.pop(context),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Text(
              'Arraste e pinça para posicionar. O círculo mostra como a foto aparecerá no perfil.',
              style: AppTypography.bodyMuted.copyWith(color: Colors.white.withValues(alpha: 0.85)),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Crop(
                controller: _cropController,
                image: widget.imageBytes,
                withCircleUi: true,
                maskColor: AppColors.movlyPurpleDeep.withValues(alpha: 0.72),
                baseColor: AppColors.movlyPurpleDeep,
                radius: 20,
                onStatusChanged: (status) {
                  if (!mounted) return;
                  setState(() => _cropStatus = status);
                },
                onCropped: _onCropped,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ConnectPrimaryButton(
                label: _cropping
                    ? 'Salvando…'
                    : _cropStatus == CropStatus.loading
                        ? 'Carregando…'
                        : 'Usar esta foto',
                icon: Icons.check_rounded,
                onPressed: _canConfirmCrop ? _confirmCrop : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}