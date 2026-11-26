import 'package:flutter/material.dart';

import '../models/network_social_contacts.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/external_links.dart';
import 'gym_social_brand_icons.dart';

NetworkSocialContacts? effectiveNetworkSocial({
  NetworkSocialContacts? fromNetwork,
  NetworkSocialContacts? fromUnit,
}) {
  if (fromNetwork != null && fromNetwork.hasAny) return fromNetwork;
  if (fromUnit != null && fromUnit.hasAny) return fromUnit;
  return null;
}

const _socialIconGap = 12.0;
const _socialIconSize = 42.0;
const _socialLabelFontSize = 8.5;

class GymNetworkContactsSection extends StatelessWidget {
  const GymNetworkContactsSection({
    super.key,
    required this.social,
    this.title = 'Contatos e redes',
    this.subtitle = 'Links cadastrados pela academia no portal parceiro.',
    this.includeWhatsApp = true,
  });

  final NetworkSocialContacts social;
  final String title;
  final String? subtitle;
  final bool includeWhatsApp;

  @override
  Widget build(BuildContext context) {
    final items = _contactItems(social, includeWhatsApp: includeWhatsApp);
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.sectionTitle),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: AppTypography.bodyMuted.copyWith(fontSize: 13),
          ),
        ],
        const SizedBox(height: AppSpacing.item),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.hardEdge,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: _socialIconGap),
                _SocialLinkTile(
                  item: items[i],
                  iconSize: _socialIconSize,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactItem {
  const _ContactItem({
    required this.kind,
    required this.label,
    required this.url,
  });

  final String kind;
  final String label;
  final String url;
}

List<_ContactItem> _contactItems(
  NetworkSocialContacts social, {
  required bool includeWhatsApp,
}) {
  final out = <_ContactItem>[];

  void add(String kind, String raw, String label) {
    final url = normalizeSocialUrl(kind, raw);
    if (url.isEmpty) return;
    out.add(_ContactItem(kind: kind, label: label, url: url));
  }

  add('website', social.website, 'Site');
  add('instagram', social.instagram, 'Instagram');
  add('facebook', social.facebook, 'Facebook');
  if (includeWhatsApp) {
    add('whatsapp', social.whatsapp, 'WhatsApp');
  }
  add('tiktok', social.tiktok, 'TikTok');
  add('youtube', social.youtube, 'YouTube');
  add('linkedin', social.linkedin, 'LinkedIn');

  return out;
}

class _SocialLinkTile extends StatelessWidget {
  const _SocialLinkTile({
    required this.item,
    this.iconSize = 48,
  });

  final _ContactItem item;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            final uri = Uri.tryParse(item.url);
            if (uri == null) return;
            final ok = await openUrl(uri);
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Não foi possível abrir ${item.label}.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(20),
          splashColor: AppColors.purpleSoft,
          highlightColor: AppColors.limeSoft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GymSocialBrandIcon(kind: item.kind, size: iconSize),
                const SizedBox(height: 6),
                SizedBox(
                  width: iconSize,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: AppTypography.label.copyWith(
                        fontSize: _socialLabelFontSize,
                        color: AppColors.foregroundSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}