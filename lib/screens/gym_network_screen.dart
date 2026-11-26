import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../data/gym_network_repository.dart';
import '../data/open_hours_format.dart';
import '../models/gym_network.dart';
import '../state/catalog_state.dart';
import '../models/gym.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/gym_hero_sliver_app_bar.dart';
import '../widgets/gym_hero_visual.dart';
import '../widgets/gym_network_contacts_section.dart';
import '../widgets/gym_photo_gallery.dart';
import '../widgets/gym_open_hours_section.dart';
import '../widgets/gym_unit_enrollment_content.dart';
import '../widgets/gym_unit_address_section.dart';
import '../utils/external_links.dart';

/// Rede: uma tela com seletor de unidade + contratação (sem lista de cards).
class GymNetworkScreen extends StatefulWidget {
  const GymNetworkScreen({
    super.key,
    required this.network,
    this.initialUnit,
  });

  final GymNetwork network;
  final Gym? initialUnit;

  @override
  State<GymNetworkScreen> createState() => _GymNetworkScreenState();
}

class _GymNetworkScreenState extends State<GymNetworkScreen> {
  List<Gym>? _units;
  Gym? _selected;
  String? _expandedUnitId;
  bool _initialized = false;
  bool _addressEnrichStarted = false;
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final catalog = context.read<CatalogState>();
    final repository = GymNetworkRepository(catalog);
    _units = repository.unitsForNetwork(widget.network.id);
    _selected = _resolveInitialUnit(_units!);
    _enrichUnitAddresses(catalog);
  }

  Future<void> _enrichUnitAddresses(CatalogState catalog) async {
    if (_addressEnrichStarted || _units == null) return;
    _addressEnrichStarted = true;
    await catalog.ensureUnitsAddress(_units!.map((u) => u.id));
    if (!mounted) return;
    final repository = GymNetworkRepository(catalog);
    final units = repository.unitsForNetwork(widget.network.id);
    setState(() {
      _units = units;
      _selected = _resolveInitialUnit(units);
    });
  }

  Gym _resolveInitialUnit(List<Gym> units) {
    final initial = widget.initialUnit;
    if (initial != null) {
      final match = units.where((u) => u.id == initial.id);
      if (match.isNotEmpty) return match.first;
    }
    return units.first;
  }

  void _onUnitCardTap(Gym unit) {
    final fromCatalog = context.read<CatalogState>().repository.gymById(unit.id) ?? unit;
    setState(() {
      _selected = fromCatalog;
      if (_expandedUnitId == unit.id) {
        _expandedUnitId = null;
      } else {
        _expandedUnitId = unit.id;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_units == null || _selected == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final units = _units!;
    final gym = _selected!;
    final catalogNetwork =
        context.watch<CatalogState>().repository.networkById(widget.network.id) ?? widget.network;
    final networkSocial = catalogNetwork.social;
    final hasHeroPhoto = GymHeroVisual.hasCoverPhoto(gym);
    final dailyUnits = units.where((u) => u.offersPurchasableDailyPass).toList();
    final double? minDaily = dailyUnits.isEmpty
        ? null
        : dailyUnits.map((u) => u.dailyPassPrice).reduce((a, b) => a < b ? a : b);
    final minPlan = units
        .expand((u) => u.plans.map((p) => p.pricePerMonth))
        .reduce((a, b) => a < b ? a : b);
    return Scaffold(
      backgroundColor: AppColors.surface,
      bottomNavigationBar: gymUnitStickyActions(context, gym),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          GymHeroSliverAppBar(
            scrollController: _scrollController,
            title: widget.network.name,
            hasHeroPhoto: hasHeroPhoto,
            expandedSubtitle: gym.unitLabel,
            heroBackground: GymPhotoGallery(
              key: ValueKey(gym.id),
              gym: gym,
              network: widget.network,
              height: GymHeroSliverAppBar.heroVisualHeight(context, hasHeroPhoto),
              logoHeight: 64,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageX, 12, AppSpacing.pageX, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _NetworkSummaryStrip(
                  network: widget.network,
                  unitCount: units.length,
                  minDaily: minDaily,
                  minPlan: minPlan,
                ),
                const SizedBox(height: AppSpacing.section),
                ...gymUnitDescriptionBlocks(gym),
                if (networkSocial != null && networkSocial.hasProfileLinks) ...[
                  const SizedBox(height: AppSpacing.section),
                  GymNetworkContactsSection(
                    social: networkSocial,
                    title: 'Redes sociais',
                    subtitle: null,
                    includeWhatsApp: false,
                  ),
                ],
                const SizedBox(height: AppSpacing.section),
                Text('Unidades da rede', style: AppTypography.sectionTitle),
                const SizedBox(height: 4),
                Text(
                  units.length == 1
                      ? 'Uma unidade cadastrada nesta rede'
                      : '${units.length} unidades · toque para ver detalhes e contratar',
                  style: AppTypography.bodyMuted,
                ),
                const SizedBox(height: AppSpacing.item),
                _NetworkUnitList(
                  units: units,
                  selected: gym,
                  expandedUnitId: _expandedUnitId,
                  onUnitTap: _onUnitCardTap,
                ),
                const SizedBox(height: AppSpacing.block),
                ...gymUnitEnrollmentSections(
                  context,
                  gym,
                  catalogNetwork,
                  showDescription: false,
                  showLocationBlock: false,
                  showNetworkContacts: false,
                  showOpenHours: false,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _NetworkSummaryStrip extends StatelessWidget {
  const _NetworkSummaryStrip({
    required this.network,
    required this.unitCount,
    required this.minDaily,
    required this.minPlan,
  });

  final GymNetwork network;
  final int unitCount;
  final double? minDaily;
  final double minPlan;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (network.logoSource != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: network.brandLogoAsset != null
                  ? Image.asset(
                      network.brandLogoAsset!,
                      height: 44,
                      width: 44 * network.brandLogoWidthFactor,
                      fit: BoxFit.contain,
                    )
                  : Image.network(
                      network.brandLogoUrl!,
                      height: 44,
                      width: 44 * network.brandLogoWidthFactor,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(network.name, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                if (network.tagline != null) ...[
                  const SizedBox(height: 2),
                  Text(network.tagline!, style: AppTypography.bodyMuted, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 6),
                Text(
                  minDaily != null
                      ? '$unitCount unidade${unitCount == 1 ? '' : 's'} · a partir de R\$ ${minDaily!.toStringAsFixed(2)} diária · R\$ ${minPlan.toStringAsFixed(0)}/mês'
                      : '$unitCount unidade${unitCount == 1 ? '' : 's'} · planos a partir de R\$ ${minPlan.toStringAsFixed(0)}/mês',
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NetworkUnitList extends StatelessWidget {
  const _NetworkUnitList({
    required this.units,
    required this.selected,
    required this.expandedUnitId,
    required this.onUnitTap,
  });

  final List<Gym> units;
  final Gym selected;
  final String? expandedUnitId;
  final ValueChanged<Gym> onUnitTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < units.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _NetworkUnitCard(
            unit: units[i],
            selected: units[i].id == selected.id,
            expanded: units[i].id == expandedUnitId,
            onTap: () => onUnitTap(units[i]),
          ),
        ],
      ],
    );
  }
}

class _NetworkUnitCard extends StatelessWidget {
  const _NetworkUnitCard({
    required this.unit,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final Gym unit;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  String get _collapsedSubtitle {
    final lines = unit.addressLines;
    if (lines.isNotEmpty) return lines.first;
    return unit.locationLabel;
  }

  @override
  Widget build(BuildContext context) {
    final hasOpenHours = openHoursRows(
      weeklySchedule: unit.weeklySchedule,
      summary: unit.openHours,
    ).isNotEmpty;

    final borderColor = expanded ? AppColors.primary : AppColors.border;
    final borderWidth = expanded ? 1.5 : 1.0;

    return Material(
      color: AppColors.surface,
      elevation: expanded ? 1 : 0,
      shadowColor: AppColors.movlyInk.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: selected ? 4 : 0,
                    color: AppColors.lime,
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(selected ? 12 : 14, 12, 14, expanded ? 14 : 12),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    unit.unitLabel,
                                    style: AppTypography.cardTitle.copyWith(fontSize: 15),
                                  ),
                                ),
                                Text(
                                  '${unit.distanceKm.toStringAsFixed(1)} km',
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.foregroundSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                  size: 22,
                                  color: AppColors.textMuted,
                                ),
                              ],
                            ),
                            if (!expanded) ...[
                              const SizedBox(height: 4),
                              Text(
                                _collapsedSubtitle,
                                style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (selected) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Unidade ativa para contratação',
                                  style: AppTypography.label.copyWith(
                                    fontSize: 10,
                                    color: AppColors.movlyPurpleStrong,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                            if (expanded) ...[
                              const SizedBox(height: 10),
                              GymUnitAddressLines(
                                gym: unit,
                                style: AppTypography.bodyMuted.copyWith(height: 1.35),
                              ),
                              if (hasOpenHours) ...[
                                const SizedBox(height: 10),
                                GymOpenHoursSection(
                                  weeklySchedule: unit.weeklySchedule,
                                  summary: unit.openHours,
                                  compact: true,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () async {
                                      await openGymInMaps(unit);
                                    },
                                    icon: const Icon(Icons.map_outlined, size: 18),
                                    label: const Text('Mapa'),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (selected)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceMuted,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Ativa',
                                        style: AppTypography.label.copyWith(
                                          fontSize: 10,
                                          color: AppColors.onLime,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
