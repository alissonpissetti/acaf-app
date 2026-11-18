import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/connect_domain.dart';
import '../models/gym.dart';
import '../services/check_in_location.dart';
import '../state/app_state.dart';
import '../state/location_state.dart';
import '../utils/geo_distance.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/connect_primary_button.dart';

/// Check-in na unidade: o usuário confirma manualmente (GPS + API).
class MemberCheckInScreen extends StatefulWidget {
  const MemberCheckInScreen({
    super.key,
    required this.gym,
    this.planName,
    this.checkInCode,
  });

  final Gym gym;
  final String? planName;
  final String? checkInCode;

  @override
  State<MemberCheckInScreen> createState() => _MemberCheckInScreenState();
}

class _MemberCheckInScreenState extends State<MemberCheckInScreen> {
  static const _partnerPollInterval = Duration(seconds: 5);
  static const _partnerPollTimeout = Duration(minutes: 45);

  _CheckInPhase _phase = _CheckInPhase.ready;
  String? _message;
  double? _distanceKm;
  bool _loadingLocation = false;
  Timer? _partnerStatusTimer;
  DateTime? _partnerPollStartedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareScreen());
  }

  @override
  void dispose() {
    _stopPartnerStatusPolling();
    super.dispose();
  }

  Future<void> _prepareScreen() async {
    setState(() {
      _phase = _CheckInPhase.ready;
      _message = null;
    });

    final appState = context.read<AppState>();
    final location = context.read<LocationState>();

    final needsGpsForDistance = _gymHasCoordinates &&
        (location.lastLatitude == null || location.lastLongitude == null);

    if (needsGpsForDistance) {
      setState(() => _loadingLocation = true);
    }

    await Future.wait<void>([
      ConnectDomain.load().then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {}),
      appState.refreshConnectProfile().then((_) {
        if (mounted) setState(() {});
      }),
      _refreshDistance(),
    ]);

    if (!mounted) return;
    final confirmedToday = appState.confirmedCheckInToday;
    final pendingToday = appState.pendingCheckInToday;
    setState(() {
      _loadingLocation = false;
      if (confirmedToday) {
        _phase = _CheckInPhase.error;
        _message =
            'Você já fez check-in hoje na rede. Apenas 1 entrada por dia é permitida após confirmação na recepção.';
      } else if (pendingToday) {
        _phase = _CheckInPhase.waitingPartner;
        _message = 'Pedido enviado. Mostre esta tela na recepção para confirmar a entrada.';
      }
    });
    if (pendingToday && !confirmedToday) {
      _startPartnerStatusPolling();
    }
  }

  bool get _gymHasCoordinates =>
      widget.gym.latitude != null && widget.gym.longitude != null;

  Future<void> _refreshDistance() async {
    if (widget.gym.latitude == null || widget.gym.longitude == null) {
      setState(() => _distanceKm = null);
      return;
    }

    try {
      final location = context.read<LocationState>();
      final (userLat, userLng) = location.lastLatitude != null && location.lastLongitude != null
          ? (location.lastLatitude!, location.lastLongitude!)
          : await _userCoordsFromGps();
      final km = GeoDistance.kmBetween(
        userLat,
        userLng,
        widget.gym.latitude!,
        widget.gym.longitude!,
      );
      if (mounted) setState(() => _distanceKm = km);
    } catch (_) {
      if (mounted) setState(() => _distanceKm = null);
    }
  }

  Future<(double, double)> _userCoordsFromGps() async {
    final position = await CheckInLocationService().resolvePositionForCheckIn(
      gymLatitude: widget.gym.latitude,
      gymLongitude: widget.gym.longitude,
    );
    return (position.latitude, position.longitude);
  }

  Future<void> _runCheckIn() async {
    setState(() {
      _phase = _CheckInPhase.loading;
      _message = null;
    });

    final error = await context.read<AppState>().performGeoCheckIn(
      gym: widget.gym,
      checkInCode: widget.checkInCode,
    );

    if (!mounted) return;

    if (error == null) {
      await context.read<AppState>().refreshConnectProfile();
      final pending = context.read<AppState>().pendingCheckInToday;
      final confirmed = context.read<AppState>().confirmedCheckInToday;
      setState(() {
        if (confirmed) {
          _phase = _CheckInPhase.success;
          _message = 'Entrada confirmada na recepção.';
        } else if (pending) {
          _phase = _CheckInPhase.waitingPartner;
          _message = 'Pedido enviado. Mostre esta tela na recepção para confirmar a entrada.';
        } else {
          _phase = _CheckInPhase.success;
          _message = 'Check-in registrado.';
        }
      });
      if (pending && !confirmed) {
        _startPartnerStatusPolling();
      } else {
        _stopPartnerStatusPolling();
      }
    } else {
      setState(() {
        _phase = _CheckInPhase.error;
        _message = error;
      });
    }
  }

  bool get _isDistanceError =>
      _message != null &&
      (_message!.contains('km') || _message!.toLowerCase().contains('localização'));

  bool get _isDuplicateError =>
      _message != null &&
      (_message!.toLowerCase().contains('já fez check-in') ||
          _message!.toLowerCase().contains('apenas 1 entrada'));

  void _startPartnerStatusPolling() {
    _stopPartnerStatusPolling();
    _partnerPollStartedAt = DateTime.now();
    _partnerStatusTimer = Timer.periodic(_partnerPollInterval, (_) => _pollPartnerStatus());
    unawaited(_pollPartnerStatus());
  }

  void _stopPartnerStatusPolling() {
    _partnerStatusTimer?.cancel();
    _partnerStatusTimer = null;
    _partnerPollStartedAt = null;
  }

  Future<void> _pollPartnerStatus() async {
    if (!mounted || _phase != _CheckInPhase.waitingPartner) return;

    final started = _partnerPollStartedAt;
    if (started != null && DateTime.now().difference(started) > _partnerPollTimeout) {
      _stopPartnerStatusPolling();
      return;
    }

    await context.read<AppState>().refreshCheckInPartnerStatus();
    if (!mounted || _phase != _CheckInPhase.waitingPartner) return;

    final app = context.read<AppState>();
    if (app.confirmedCheckInToday) {
      _stopPartnerStatusPolling();
      setState(() {
        _phase = _CheckInPhase.success;
        _message = 'Entrada confirmada na recepção.';
      });
      return;
    }
    if (!app.pendingCheckInToday) {
      _stopPartnerStatusPolling();
      setState(() {
        _phase = _CheckInPhase.ready;
        _message = 'O pedido não está mais pendente. Toque em Confirmar check-in se ainda precisar entrar.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.watch<AppState>().primaryGym;
    final progress = primary != null && primary.gymId == widget.gym.id
        ? primary.switchProgressLabel
        : null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Check-in')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.pageX),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.gym.name, style: AppTypography.sectionTitle),
            const SizedBox(height: 4),
            Text(widget.gym.locationLabel, style: AppTypography.bodyMuted),
            if (widget.planName != null) ...[
              const SizedBox(height: 8),
              Text('Plano: ${widget.planName}', style: AppTypography.caption),
            ],
            if (progress != null) ...[
              const SizedBox(height: 8),
              Text(progress, style: AppTypography.caption.copyWith(color: AppColors.orangeDark)),
            ],
            if (_loadingLocation) ...[
              const SizedBox(height: 8),
              Text('Obtendo localização…', style: AppTypography.caption),
            ] else if (_distanceKm != null) ...[
              const SizedBox(height: 8),
              Text(
                'Você está ${_distanceKm!.toStringAsFixed(1).replaceAll('.', ',')} km desta unidade.',
                style: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: AppSpacing.section),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _phaseIcon(),
                    const SizedBox(height: 16),
                    Text(
                      _phaseTitle(),
                      style: AppTypography.cardTitle,
                      textAlign: TextAlign.center,
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _message!,
                        style: AppTypography.bodyMuted,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (_phase == _CheckInPhase.waitingPartner) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Consultando confirmação da academia a cada ${_partnerPollInterval.inSeconds} s…',
                        style: AppTypography.caption,
                        textAlign: TextAlign.center,
                      ),
                    ] else if (_phase == _CheckInPhase.ready && _message == null) ...[
                      const SizedBox(height: 8),
                      Text(
                        ConnectDomain.checkInConfirmHint,
                        style: AppTypography.bodyMuted,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      ConnectDomain.checkInFooterHint,
                      style: AppTypography.caption,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            if (_phase == _CheckInPhase.ready && !_isDuplicateError) ...[
              ConnectPrimaryButton(
                label: _loadingLocation ? 'Obtendo localização…' : 'Confirmar check-in',
                onPressed: _loadingLocation ? null : () => _runCheckIn(),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
            ],
            if (_phase == _CheckInPhase.error) ...[
              if (!_isDuplicateError) ...[
                OutlinedButton(
                  onPressed: () => _prepareScreen(),
                  child: const Text('Atualizar localização'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _runCheckIn(),
                  child: const Text('Tentar novamente'),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
            ],
            if (_phase == _CheckInPhase.waitingPartner) ...[
              OutlinedButton(
                onPressed: () => _pollPartnerStatus(),
                child: const Text('Verificar agora'),
              ),
              const SizedBox(height: 8),
            ],
            if (_phase == _CheckInPhase.success ||
                _phase == _CheckInPhase.waitingPartner ||
                _phase == _CheckInPhase.loading)
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _phaseIcon() {
    switch (_phase) {
      case _CheckInPhase.ready:
        return Icon(Icons.qr_code_scanner_rounded, size: 88, color: AppColors.orange);
      case _CheckInPhase.loading:
        return const SizedBox(
          width: 72,
          height: 72,
          child: CircularProgressIndicator(strokeWidth: 3),
        );
      case _CheckInPhase.success:
        return Icon(Icons.check_circle_rounded, size: 88, color: Colors.green.shade600);
      case _CheckInPhase.waitingPartner:
        return Icon(Icons.hourglass_top_rounded, size: 88, color: AppColors.orange);
      case _CheckInPhase.error:
        if (_isDuplicateError) {
          return Icon(Icons.info_outline_rounded, size: 88, color: AppColors.orangeDark);
        }
        if (_isDistanceError) {
          return Icon(Icons.location_off_rounded, size: 88, color: AppColors.orangeDark);
        }
        return Icon(Icons.error_outline_rounded, size: 88, color: AppColors.orangeDark);
    }
  }

  String _phaseTitle() {
    switch (_phase) {
      case _CheckInPhase.ready:
        return 'Pronto para check-in';
      case _CheckInPhase.loading:
        return ConnectDomain.checkInDistanceEnforced
            ? 'Validando localização…'
            : 'Registrando check-in…';
      case _CheckInPhase.success:
        return 'Check-in confirmado';
      case _CheckInPhase.waitingPartner:
        return 'Aguardando confirmação';
      case _CheckInPhase.error:
        if (_isDuplicateError) return 'Check-in já realizado hoje';
        return 'Check-in não realizado';
    }
  }

}

enum _CheckInPhase { ready, loading, success, waitingPartner, error }
