import '../data/connect_domain.dart';

/// Academia principal do associado na plataforma (frequência mensal).
class PrimaryGymChoice {
  PrimaryGymChoice({
    required this.gymId,
    required this.gymName,
    required this.chosenAt,
    this.firstCheckInAt,
    this.checkInsSinceFirst = 0,
    int? minCheckInsToChange,
  }) : minCheckInsToChange = minCheckInsToChange ?? ConnectDomain.gymSwitchMinCheckinsAtUnitOrDefault;

  final String gymId;
  final String gymName;
  final DateTime chosenAt;
  final DateTime? firstCheckInAt;
  final int checkInsSinceFirst;
  final int minCheckInsToChange;

  bool get hasStartedCheckIns => firstCheckInAt != null;

  bool get canChangeToAnotherGym => checkInsSinceFirst >= minCheckInsToChange;

  int get remainingCheckInsBeforeChange {
    final left = minCheckInsToChange - checkInsSinceFirst;
    return left < 0 ? 0 : left;
  }

  /// Progresso de check-ins confirmados na academia principal (ex.: «1 de 12»).
  String get switchProgressLabel {
    if (canChangeToAnotherGym) {
      return '$checkInsSinceFirst de $minCheckInsToChange check-ins confirmados · você já pode trocar de unidade principal.';
    }
    if (checkInsSinceFirst == 0 && !hasStartedCheckIns) {
      return '0 de $minCheckInsToChange check-ins confirmados · faça o primeiro check-in na recepção para iniciar a contagem.';
    }
    return '$checkInsSinceFirst de $minCheckInsToChange check-ins confirmados · faltam $remainingCheckInsBeforeChange para trocar de academia principal.';
  }

  PrimaryGymChoice copyWith({
    DateTime? firstCheckInAt,
    int? checkInsSinceFirst,
    int? minCheckInsToChange,
  }) {
    return PrimaryGymChoice(
      gymId: gymId,
      gymName: gymName,
      chosenAt: chosenAt,
      firstCheckInAt: firstCheckInAt ?? this.firstCheckInAt,
      checkInsSinceFirst: checkInsSinceFirst ?? this.checkInsSinceFirst,
      minCheckInsToChange: minCheckInsToChange ?? this.minCheckInsToChange,
    );
  }
}
