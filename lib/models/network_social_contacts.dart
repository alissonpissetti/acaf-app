class NetworkSocialContacts {
  const NetworkSocialContacts({
    this.website = '',
    this.instagram = '',
    this.facebook = '',
    this.whatsapp = '',
    this.tiktok = '',
    this.youtube = '',
    this.linkedin = '',
  });

  final String website;
  final String instagram;
  final String facebook;
  final String whatsapp;
  final String tiktok;
  final String youtube;
  final String linkedin;

  bool get hasAny =>
      [website, instagram, facebook, whatsapp, tiktok, youtube, linkedin].any((v) => v.trim().isNotEmpty);

  /// Site e redes sociais (sem WhatsApp), como no cadastro da rede no parceiro.
  bool get hasProfileLinks =>
      [website, instagram, facebook, tiktok, youtube, linkedin].any((v) => v.trim().isNotEmpty);

  factory NetworkSocialContacts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const NetworkSocialContacts();
    String field(String key) => (json[key] as String? ?? '').trim();
    return NetworkSocialContacts(
      website: field('website'),
      instagram: field('instagram'),
      facebook: field('facebook'),
      whatsapp: field('whatsapp'),
      tiktok: field('tiktok'),
      youtube: field('youtube'),
      linkedin: field('linkedin'),
    );
  }
}