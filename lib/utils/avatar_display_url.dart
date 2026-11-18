/// Mesma ideia do adm: quebra cache quando o arquivo público mantém o mesmo path.
String withAvatarCacheBust(String url, int version) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return trimmed;
  if (version <= 0) return trimmed;
  try {
    final uri = Uri.parse(trimmed);
    final qp = Map<String, String>.from(uri.queryParameters);
    qp['v'] = '$version';
    return uri.replace(queryParameters: qp).toString();
  } catch (_) {
    final separator = trimmed.contains('?') ? '&' : '?';
    return '$trimmed${separator}v=$version';
  }
}