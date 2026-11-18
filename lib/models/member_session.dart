import '../services/connect_api.dart';

String _idFromJson(Object? raw) {
  if (raw == null) return '';
  if (raw is String) return raw.trim();
  return raw.toString().trim();
}

class MemberUserProfile {
  const MemberUserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.cpf,
    this.mobilePhone,
    this.avatarUrl,
    this.avatarColor,
  });

  final String id;
  final String name;
  final String email;
  final String? cpf;
  final String? mobilePhone;
  final String? avatarUrl;
  final String? avatarColor;

  MemberUserProfile copyWith({
    String? id,
    String? name,
    String? email,
    String? cpf,
    String? mobilePhone,
    String? avatarUrl,
    String? avatarColor,
  }) {
    return MemberUserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      cpf: cpf ?? this.cpf,
      mobilePhone: mobilePhone ?? this.mobilePhone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarColor: avatarColor ?? this.avatarColor,
    );
  }

  factory MemberUserProfile.fromJson(Map<String, dynamic> json) {
    return MemberUserProfile(
      id: _idFromJson(json['id']),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      cpf: json['cpf'] as String?,
      mobilePhone: json['mobilePhone'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      avatarColor: json['avatarColor'] as String?,
    );
  }
}

class MemberSession {
  const MemberSession({
    required this.accessToken,
    required this.user,
    this.connectProfile,
  });

  final String accessToken;
  final MemberUserProfile user;
  final ConnectMemberProfile? connectProfile;

  factory MemberSession.fromAuthJson(Map<String, dynamic> json, {required String accessToken}) {
    final userJson = json['user'] as Map<String, dynamic>? ?? const {};
    final profileJson = json['connectProfile'];
    ConnectMemberProfile? profile;
    if (profileJson is Map<String, dynamic>) {
      profile = ConnectMemberProfile.fromJson(profileJson);
    }
    return MemberSession(
      accessToken: accessToken,
      user: MemberUserProfile.fromJson(userJson),
      connectProfile: profile,
    );
  }

  factory MemberSession.fromMeJson(Map<String, dynamic> json, {required String accessToken}) {
    final userJson = json['user'] as Map<String, dynamic>? ?? const {};
    final profileJson = json['connectProfile'];
    ConnectMemberProfile? profile;
    if (profileJson is Map<String, dynamic>) {
      profile = ConnectMemberProfile.fromJson(profileJson);
    }
    return MemberSession(
      accessToken: accessToken,
      user: MemberUserProfile.fromJson(userJson),
      connectProfile: profile,
    );
  }

  MemberSession copyWithUser(MemberUserProfile user) {
    return MemberSession(
      accessToken: accessToken,
      user: user,
      connectProfile: connectProfile,
    );
  }
}