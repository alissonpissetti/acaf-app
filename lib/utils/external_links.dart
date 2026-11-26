import 'package:url_launcher/url_launcher.dart';

import '../models/gym.dart';

Future<bool> openUrl(Uri uri) async {
  if (await canLaunchUrl(uri)) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<bool> openGymInMaps(Gym gym) async {
  final lat = gym.latitude;
  final lng = gym.longitude;
  if (lat != null && lng != null) {
    final query = Uri.encodeComponent('$lat,$lng');
    return openUrl(Uri.parse('https://maps.google.com/maps?q=$query'));
  }

  final addressQuery = gym.mapsSearchQuery;
  if (addressQuery.isEmpty) return false;
  final encoded = Uri.encodeComponent(addressQuery);
  return openUrl(Uri.parse('https://maps.google.com/maps?q=$encoded'));
}

String normalizeSocialUrl(String kind, String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  if (value.startsWith('http://') || value.startsWith('https://')) return value;

  switch (kind) {
    case 'website':
      if (value.contains('.')) return 'https://$value';
      return value;
    case 'instagram':
      final handle = value.replaceFirst(RegExp(r'^@'), '');
      if (handle.contains('instagram.com')) return 'https://$handle'.replaceFirst('https://https://', 'https://');
      return 'https://instagram.com/$handle';
    case 'facebook':
      if (value.contains('facebook.com')) return 'https://$value'.replaceFirst('https://https://', 'https://');
      return 'https://facebook.com/$value';
    case 'tiktok':
      final handle = value.replaceFirst(RegExp(r'^@'), '');
      if (handle.contains('tiktok.com')) return 'https://$handle';
      return 'https://tiktok.com/@$handle';
    case 'youtube':
      if (value.contains('youtube.com') || value.contains('youtu.be')) {
        return value.startsWith('http') ? value : 'https://$value';
      }
      return 'https://youtube.com/$value';
    case 'linkedin':
      if (value.contains('linkedin.com')) return value.startsWith('http') ? value : 'https://$value';
      return 'https://linkedin.com/in/$value';
    case 'whatsapp':
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.isEmpty) return '';
      return 'https://wa.me/$digits';
    default:
      return value;
  }
}