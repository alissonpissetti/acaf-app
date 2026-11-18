class MemberCheckInHistoryItem {
  const MemberCheckInHistoryItem({
    required this.id,
    required this.unitId,
    required this.unitName,
    required this.type,
    required this.modalityLabel,
    required this.validatedAt,
    required this.status,
  });

  final String id;
  final String unitId;
  final String unitName;
  final String type;
  final String modalityLabel;
  final DateTime? validatedAt;
  final String status;

  String get statusLabel {
    switch (status) {
      case 'validated':
        return 'Confirmado';
      case 'pending_partner':
        return 'Aguardando recepção';
      default:
        return 'Registrado';
    }
  }

  factory MemberCheckInHistoryItem.fromJson(Map<String, dynamic> json) {
    return MemberCheckInHistoryItem(
      id: json['id'] as String? ?? '',
      unitId: json['unitId'] as String? ?? '',
      unitName: json['unitName'] as String? ?? '',
      type: json['type'] as String? ?? 'connect_member',
      modalityLabel: json['modalityLabel'] as String? ?? 'Plano Movly',
      validatedAt: DateTime.tryParse(json['validatedAt'] as String? ?? ''),
      status: json['status'] as String? ?? 'validated',
    );
  }
}