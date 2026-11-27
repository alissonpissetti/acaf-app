import 'dart:ui';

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
  static const _contentHeight = 58.0;

  static Color get _barBackground => AppColors.primary.withValues(alpha: 0.88);
  static const _barBorder = Color(0x24FFFFFF);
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

  Widget _barChrome({required Widget child}) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _barBackground,
            border: const Border(top: BorderSide(color: _barBorder)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _navBar({
    required BuildContext context,
    required int selectedIndex,
    required ValueChanged<int> onDestinationSelected,
    required List<NavigationDestination> destinations,
  }) {
    final bottomInset = bottomSafe(context);
    return _barChrome(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: _contentHeight,
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: NavigationBar(
              height: _contentHeight,
              backgroundColor: Colors.transparent,
              elevation: 0,
              shadowColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              destinations: destinations,
            ),
          ),
        ),
      ),
    );
  }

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
      final bottomInset = bottomSafe(context);
      return _barChrome(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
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

    final destinations = hasCheckIn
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
          ];

    return Theme(
      data: Theme.of(context).copyWith(navigationBarTheme: navTheme),
      child: _navBar(
        context: context,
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
        destinations: destinations,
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
