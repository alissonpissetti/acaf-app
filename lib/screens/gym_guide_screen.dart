import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/associates_repository.dart';
import '../state/catalog_state.dart';
import '../models/associate_search_filters.dart';
import '../models/gym.dart';
import '../state/app_state.dart';
import '../state/location_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/connect_bottom_nav.dart';
import '../widgets/gym_card.dart';
import '../widgets/gym_card_skeleton.dart';
import '../widgets/home_quick_actions_panel.dart';
import '../widgets/movly_discover_card.dart';
import '../widgets/movly_empty_state.dart';
import '../widgets/movly_home_header.dart';
import '../widgets/explore_associates_map.dart';
import '../widgets/explore_view_toggle.dart';
import 'financial_screen.dart';
import 'gym_network_screen.dart';
import 'member_check_in_screen.dart';
import 'user_account_screen.dart';

/// Tela inicial: associados ordenados por distância.
class HomeAssociatesScreen extends StatefulWidget {
  const HomeAssociatesScreen({super.key});

  @override
  State<HomeAssociatesScreen> createState() => _HomeAssociatesScreenState();
}

class _HomeAssociatesScreenState extends State<HomeAssociatesScreen> {
  final _scrollController = ScrollController();
  AssociatesRepository? _repository;
  AssociateSearchFilters _filters = AssociateSearchFilters.empty;
  int _visibleCount = AssociatesRepository.homePageSize;
  bool _loadingMore = false;
  String? _listCityFilter;
  ExploreViewMode _viewMode = ExploreViewMode.list;
  final Map<String, Gym> _mapGymsById = {};
  int _mapViewportRequestGen = 0;
  bool _mapViewportLoading = false;
  String? _mapSeedKey;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollNearEnd);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollNearEnd);
    _scrollController.dispose();
    super.dispose();
  }

  void _resetPagination() {
    _visibleCount = AssociatesRepository.homePageSize;
    _loadingMore = false;
  }

  void _onScrollNearEnd() {
    if (!_scrollController.hasClients || _loadingMore) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels < position.maxScrollExtent - 400) return;
    _loadMoreAssociates();
  }

  Future<void> _loadMoreAssociates() async {
    final location = context.read<LocationState>();
    final total = _associates(location).length;
    if (_visibleCount >= total) return;

    setState(() => _loadingMore = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    setState(() {
      final next = _visibleCount + AssociatesRepository.homePageSize;
      _visibleCount = next > total ? total : next;
      _loadingMore = false;
    });
  }

  Future<void> _onRefresh() async {
    final location = context.read<LocationState>();
    if (location.usingCurrentLocation) {
      await location.useCurrentLocation();
    } else {
      location.refreshDistancesFromCache();
    }
    setState(_resetPagination);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository ??= AssociatesRepository(context.read<CatalogState>());
  }

  List<Gym> _associates(LocationState location) =>
      _repository!.searchWithFilters(
        filters: _filters,
        cityFilter: location.listCityFilter,
      );

  List<Gym> _mappableGyms(List<Gym> gyms) =>
      gyms.where((g) => g.latitude != null && g.longitude != null).toList();

  String _mapSeedSignature(LocationState location) {
    return '${location.listCityFilter}|$_filters|${location.usingCurrentLocation}';
  }

  void _resetMapGyms(LocationState location, List<Gym> seed) {
    final sig = _mapSeedSignature(location);
    _mapSeedKey = sig;
    _mapGymsById
      ..clear()
      ..addEntries(seed.map((g) => MapEntry(g.id, g)));
    _mapViewportRequestGen++;
    _mapViewportLoading = false;
  }

  void _ensureMapGymsSeed(LocationState location, List<Gym> seed) {
    final sig = _mapSeedSignature(location);
    if (_mapSeedKey != sig) {
      _resetMapGyms(location, seed);
    }
  }

  List<Gym> get _mapGyms => _mapGymsById.values.toList();

  void _mergeMapGyms(Iterable<Gym> gyms) {
    var changed = false;
    for (final gym in gyms) {
      if (gym.latitude == null || gym.longitude == null) continue;
      final prev = _mapGymsById[gym.id];
      if (prev == null || !identical(prev, gym)) {
        _mapGymsById[gym.id] = gym;
        changed = true;
      }
    }
    if (changed) setState(() {});
  }

  Future<void> _onMapViewportIdle(GeoBounds bounds, LocationState location) async {
    if (_repository == null) return;
    final gen = ++_mapViewportRequestGen;
    setState(() => _mapViewportLoading = true);

    await Future<void>.delayed(Duration.zero);
    if (!mounted || gen != _mapViewportRequestGen) return;

    final inView = _repository!.searchInBounds(
      bounds: bounds,
      filters: _filters,
      cityFilter: location.listCityFilter,
      applyCityFilter: false,
    );
    _mergeMapGyms(inView);

    if (!mounted || gen != _mapViewportRequestGen) return;
    setState(() => _mapViewportLoading = false);
  }

  void _openNetwork(Gym unit) {
    final network = _repository!.networkForUnit(unit);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GymNetworkScreen(network: network, initialUnit: unit),
      ),
    );
  }

  bool get _hasActiveFilters => !_filters.isEmpty;

  void _clearAllFilters() {
    setState(() {
      _filters = AssociateSearchFilters.empty;
      _resetPagination();
    });
  }

  Gym? _primaryGym(AppState appState) {
    final gymId = appState.primaryGymId;
    if (gymId != null) {
      return _repository!.gymById(gymId);
    }
    return null;
  }

  void _openCheckInFromContext(String? planName) {
    final appState = context.read<AppState>();
    final gym = _primaryGym(appState);
    if (gym == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escolha sua academia principal em uma unidade do Guia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemberCheckInScreen(gym: gym, planName: planName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationState>();
    final catalog = context.watch<CatalogState>();
    final isMember = context.select<AppState, bool>((s) => s.activeConnectSubscription != null);
    final guest = context.select<AppState, bool>((s) => s.isGuestGuideMode);
    final primaryGymId = context.select<AppState, String?>((s) => s.primaryGymId);
    final primaryGymName = context.select<AppState, String?>((s) => s.primaryGymName);
    final planName = context.select<AppState, String?>(
      (s) => s.activeConnectSubscription?.planName,
    );
    final blockOnLocation = location.loading && location.usingCurrentLocation && !catalog.isReady;
    final allAssociates = _associates(location);
    if (_listCityFilter != location.listCityFilter) {
      _listCityFilter = location.listCityFilter;
      _resetPagination();
    }
    final associates = allAssociates.take(_visibleCount).toList();
    final hasMore = _visibleCount < allAssociates.length;
    final primaryGym = primaryGymId != null ? _repository!.gymById(primaryGymId) : null;

    final listTitle = blockOnLocation
        ? 'Buscando unidades…'
        : location.loading && location.usingCurrentLocation
            ? '${_unitsCountLabel(allAssociates.length)} (atualizando distâncias…)'
            : allAssociates.isEmpty
                ? 'Nenhum resultado'
                : '${_unitsNearYouLabel(allAssociates.length)} · ordem por distância';

    final mapCenter = location.mapCenter;
    final mappableGyms = _mappableGyms(allAssociates);
    if (_viewMode == ExploreViewMode.map) {
      _ensureMapGymsSeed(location, mappableGyms);
    }
    final mapGyms = _viewMode == ExploreViewMode.map ? _mapGyms : mappableGyms;
    final listIsEmpty = !blockOnLocation && allAssociates.isEmpty;
    final sectionSubtitle = blockOnLocation
        ? null
        : listIsEmpty
            ? 'Nenhuma unidade corresponde à busca atual'
            : _viewMode == ExploreViewMode.map
                ? 'Toque em um pin para abrir a unidade'
                : null;

    final headerChildren = <Widget>[
      const MovlyHomeHeader(),
      Transform.translate(
        offset: const Offset(0, -18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageX),
          child: MovlyDiscoverCard(
            filters: _filters,
            onFiltersChanged: (value) => setState(() {
              _filters = value;
              _resetPagination();
            }),
          ),
        ),
      ),
      const SizedBox(height: 8),
      if (isMember) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageX),
          child: HomeQuickActionsPanel(
            homeGymName: primaryGym?.name ?? primaryGymName,
            actions: [
              HomeQuickAction(
                icon: Icons.qr_code_scanner_rounded,
                label: 'Check-in',
                onTap: () => _openCheckInFromContext(planName),
              ),
              HomeQuickAction(
                icon: Icons.wallet_outlined,
                label: 'Plano',
                onTap: () => context.read<AppState>().openPlanTab(),
              ),
              HomeQuickAction(
                icon: Icons.person_outline_rounded,
                label: 'Perfil',
                onTap: () => UserAccountScreen.open(context),
              ),
              HomeQuickAction(
                icon: Icons.receipt_long_outlined,
                label: 'Financeiro',
                onTap: () => FinancialScreen.open(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.section),
      ],
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageX),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              listTitle,
              style: AppTypography.sectionTitle.copyWith(fontSize: 15, height: 1.2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (sectionSubtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                sectionSubtitle,
                style: AppTypography.bodyMuted.copyWith(fontSize: 13),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (_hasActiveFilters && !listIsEmpty)
                  TextButton(
                    onPressed: _clearAllFilters,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppColors.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text('Limpar filtros', style: AppTypography.caption),
                  ),
                const Spacer(),
                ExploreViewToggle(
                  mode: _viewMode,
                  onChanged: (mode) {
                    setState(() {
                      _viewMode = mode;
                      if (mode == ExploreViewMode.map) {
                        _mapSeedKey = null;
                      }
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.item),
          ],
        ),
      ),
    ];

    if (_viewMode == ExploreViewMode.map) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...headerChildren,
          if (!blockOnLocation && allAssociates.isEmpty && mapGyms.isEmpty)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageX,
                  8,
                  AppSpacing.pageX,
                  AppSpacing.section,
                ),
                child: Center(
                  child: MovlyEmptyState(
                    title: 'Nada por aqui ainda',
                    message:
                        'Experimente outra região no topo ou afrouxe os filtros do Guia para ver academias disponíveis.',
                    actionLabel: _hasActiveFilters ? 'Limpar filtros' : null,
                    onAction: _hasActiveFilters ? _clearAllFilters : null,
                    secondaryActionLabel: _hasActiveFilters ? 'Atualizar busca' : 'Atualizar região',
                    onSecondaryAction: () => _onRefresh(),
                  ),
                ),
              ),
            )
          else if (blockOnLocation)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onLime),
              ),
            )
          else if (mapGyms.isEmpty && !_mapViewportLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageX),
              child: MovlyEmptyState(
                title: 'Sem pins no mapa',
                message: 'As unidades desta busca ainda não têm coordenadas cadastradas. Use a lista ou arraste o mapa para outra região.',
                actionLabel: 'Ver lista',
                onAction: () => setState(() => _viewMode = ExploreViewMode.list),
              ),
            )
          else
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: ConnectBottomNav.scrollBottomPadding(context),
                ),
                child: ExploreAssociatesMap(
                  gyms: mapGyms,
                  centerLat: mapCenter.$1,
                  centerLng: mapCenter.$2,
                  showUserLocation: location.hasUserMapPosition,
                  viewportLoading: _mapViewportLoading,
                  onViewportIdle: (bounds) => _onMapViewportIdle(bounds, location),
                  onGymTap: _openNetwork,
                  onRecenter: () {
                    if (location.usingCurrentLocation) {
                      location.useCurrentLocation();
                    }
                  },
                ),
              ),
            ),
        ],
      );
    }

    return RefreshIndicator(
      color: AppColors.onLime,
      onRefresh: _onRefresh,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: Column(children: headerChildren)),
          if (listIsEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageX,
                  4,
                  AppSpacing.pageX,
                  AppSpacing.section,
                ),
                child: Align(
                  alignment: Alignment.center,
                  child: MovlyEmptyState(
                    title: 'Nada por aqui ainda',
                    message:
                        'Experimente outra região no topo ou afrouxe os filtros do Guia para ver academias disponíveis.',
                    actionLabel: _hasActiveFilters ? 'Limpar filtros' : null,
                    onAction: _hasActiveFilters ? _clearAllFilters : null,
                    secondaryActionLabel:
                        _hasActiveFilters ? 'Atualizar busca' : 'Atualizar região',
                    onSecondaryAction: () => _onRefresh(),
                  ),
                ),
              ),
            )
          else if (blockOnLocation)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onLime),
              ),
            )
          else ...[
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final associate = associates[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.pageX,
                      0,
                      AppSpacing.pageX,
                      AppSpacing.block,
                    ),
                    child: GymCard(
                      gym: associate,
                      network: _repository!.networkForUnit(associate),
                      distanceRank: index + 1,
                      cardContext: GymCardContext.homeUnitIndex,
                      networkUnitCount: _repository!.networkUnitCount(associate.networkId),
                      guideReadOnly: guest,
                      onTap: () => _openNetwork(associate),
                    ),
                  );
                },
                childCount: associates.length,
              ),
            ),
            if (_loadingMore && hasMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AppSpacing.pageX, 0, AppSpacing.pageX, AppSpacing.block),
                  child: GymCardSkeleton(),
                ),
              ),
          ],
          SliverPadding(
            padding: EdgeInsets.only(bottom: ConnectBottomNav.scrollBottomPadding(context)),
          ),
        ],
      ),
    );
  }
}

String _unitsCountLabel(int count) {
  if (count == 1) return '1 unidade';
  return '$count unidades';
}

String _unitsNearYouLabel(int count) {
  if (count == 1) return '1 unidade perto de você';
  return '$count unidades perto de você';
}
