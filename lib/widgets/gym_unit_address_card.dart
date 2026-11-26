import 'package:flutter/material.dart';

import '../models/gym.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/external_links.dart';

/// Endereço da unidade com ação para abrir no mapa nativo.
class GymUnitAddressCard extends StatelessWidget {
  const GymUnitAddressCard({super.key, required this.gym});

  final Gym gym;

  @override
  Widget build(BuildContext context) {
    final lines = gym.addressLines;
    final fallback = !gym.hasStructuredAddress;
    final canOpenMaps =
        (gym.latitude != null && gym.longitude != null) || gym.mapsSearchQuery.isNotEmpty;

    return Material(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: canOpenMaps
            ? () async {
                final ok = await openGymInMaps(gym);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Não foi possível abrir o mapa neste aparelho.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.purpleSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Endereço', style: AppTypography.label.copyWith(color: AppColors.textMuted)),
                    const SizedBox(height: 6),
                    if (fallback) ...[
                      Text(gym.locationLabel, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                      Text(gym.cityWithState, style: AppTypography.bodyMuted),
                    ] else
                      ...lines.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            line,
                            style: AppTypography.body.copyWith(height: 1.35),
                          ),
                        ),
                      ),
                    if (canOpenMaps) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Abrir no mapa',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (canOpenMaps)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}