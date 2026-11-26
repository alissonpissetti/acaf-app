import 'package:flutter/material.dart';

import '../models/gym.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/external_links.dart';

/// Linhas de endereço cadastral (rua, complemento, bairro/cidade, CEP).
class GymUnitAddressLines extends StatelessWidget {
  const GymUnitAddressLines({
    super.key,
    required this.gym,
    this.style,
  });

  final Gym gym;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? AppTypography.body.copyWith(height: 1.45);
    final lines = gym.addressLines;
    if (lines.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(line, style: textStyle),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(gym.locationLabel, style: textStyle),
        if (gym.cityWithState.isNotEmpty) Text(gym.cityWithState, style: textStyle),
      ],
    );
  }
}

/// Endereço em layout aberto (título + texto), como a seção Descrição.
class GymUnitAddressSection extends StatelessWidget {
  const GymUnitAddressSection({super.key, required this.gym});

  final Gym gym;

  @override
  Widget build(BuildContext context) {
    final canOpenMaps =
        (gym.latitude != null && gym.longitude != null) || gym.mapsSearchQuery.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Endereço', style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.tight),
        GymUnitAddressLines(gym: gym),
        if (canOpenMaps) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final ok = await openGymInMaps(gym);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Não foi possível abrir o mapa neste aparelho.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.map_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Abrir no mapa do celular',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}