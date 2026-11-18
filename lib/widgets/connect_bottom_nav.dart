import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/associates_repository.dart';
import '../state/catalog_state.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../screens/member_check_in_screen.dart';

/// Barra inferior — fundo roxo Movly; ícones e rótulos brancos.
class ConnectBottomNav extends StatelessWidget {
  const ConnectBottomNav({super.key});

  /// Altura só dos ícones + labels (sem safe area).
  static const _contentHeight = 56.0;

  static const _barBackground = AppColors.primary;
  static const _barBorder = Color(0x1FFFFFFF);
  static const _labelSelected = Colors.white;
  static const _labelUnselected = Color(0xA6FFFFFF);
  static const _iconSelected = Colors.white;
  static const _iconUnselected = Color(0xB3FFFFFF);
  static const _selectionIndicator = Color(0x33FFFFFF);

  static double bottomSafe(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom;

  static bool _hasCenterCheckIn(BuildContext context) =>
      context.select<AppState, bool>((s) => s.canUseMemberCheckIn);

  static double totalHeight(BuildContext context) =>
      _contentHeight + bottomSafe(context);

  void _openCheckIn(BuildContext context) {
    final appState = context.read<AppState>();
    final primaryId = appState.primaryGymId;
    if (primaryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escolha sua academia principal em uma unidade do Guia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final repository = AssociatesRepository(context.read<CatalogState>());
    final gym = repository.gymById(primaryId);
    if (gym == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unidade principal não encontrada.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final planName = appState.activeConnectSubscription?.planName;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemberCheckInScreen(gym: gym, planName: planName),
      ),
    );
  }

  int _selectedNavIndex(int homeTabIndex, bool hasCheckIn) {
    if (!hasCheckIn) return homeTabIndex;
    return homeTabIndex == 0 ? 0 : 2;
  }

  @override
  Widget build(BuildContext context) {
    final guest = context.select<AppState, bool>((s) => s.isGuestGuideMode);
    if (guest) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          color: _barBackground,
          border: Border(top: BorderSide(color: _barBorder)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: _contentHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.explore_rounded, size: 22, color: _iconSelected),
                const SizedBox(width: 8),
                Text(
                  'Guia de academias',
                  style: AppTypography.label.copyWith(
                    color: _labelSelected,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final homeTabIndex = context.select<AppState, int>((s) => s.homeTabIndex);
    final hasCheckIn = _hasCenterCheckIn(context);
    final selectedIndex = _selectedNavIndex(homeTabIndex, hasCheckIn);

    final navTheme = NavigationBarThemeData(
      height: _contentHeight,
      backgroundColor: Colors.transparent,
      indicatorColor: _selectionIndicator,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          height: 1,
          color: selected ? _labelSelected : _labelUnselected,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? _iconSelected : _iconUnselected,
        );
      }),
    );

    // NavigationBar já inclui SafeArea inferior — não somar padding manual (empurrava ícones).
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _barBackground,
        border: Border(top: BorderSide(color: _barBorder)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(navigationBarTheme: navTheme),
        child: NavigationBar(
          backgroundColor: _barBackground,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        selectedIndex: selectedIndex,
            onDestinationSelected: (i) {
              final state = context.read<AppState>();
              if (hasCheckIn) {
                if (i == 1) {
                  _openCheckIn(context);
                  return;
                }
                if (i == 0) {
                  state.openGuideTab();
                } else {
                  state.openPlanTab();
                }
                return;
              }
              if (i == 0) {
                state.openGuideTab();
              } else {
                state.openPlanTab();
              }
            },
            destinations: hasCheckIn
                ? const [
                    NavigationDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore_rounded),
                      label: 'Explorar',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.qr_code_scanner_outlined),
                      selectedIcon: Icon(Icons.qr_code_scanner_rounded),
                      label: 'Check-in',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.account_circle_outlined),
                      selectedIcon: Icon(Icons.account_circle_rounded),
                      label: 'Conta',
                    ),
                  ]
                : const [
                    NavigationDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore_rounded),
                      label: 'Explorar',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.account_circle_outlined),
                      selectedIcon: Icon(Icons.account_circle_rounded),
                      label: 'Conta',
                    ),
                  ],
        ),
      ),
    );
  }

  static double scrollBottomPadding(BuildContext context, {double extra = 8}) {
    return totalHeight(context) + extra;
  }

  static EdgeInsets listPadding(
    BuildContext context, {
    double horizontal = AppSpacing.pageX,
    double top = 0,
    double extraBottom = 8,
  }) {
    return EdgeInsets.fromLTRB(
      horizontal,
      top,
      horizontal,
      scrollBottomPadding(context, extra: extraBottom),
    );
  }
}
