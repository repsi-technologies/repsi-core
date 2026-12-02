import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';

/// Sponsored partner offers. REPSI never takes payment here: tapping opens the partner's own store.
final shopOffersProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String?>((ref, category) async {
  final res = await ref.watch(apiClientProvider).get(
        '/shop/offers',
        queryParameters: {if (category != null) 'category': category},
      );
  final raw = res.data;
  return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];
});

const _categories = <(String?, String)>[
  (null, 'All'),
  ('supplements', 'Supplements'),
  ('nutrition', 'Nutrition'),
  ('gear', 'Gear'),
  ('apparel', 'Apparel'),
  ('apps', 'Apps'),
];

class PartnerShopView extends ConsumerStatefulWidget {
  const PartnerShopView({super.key});

  @override
  ConsumerState<PartnerShopView> createState() => _PartnerShopViewState();
}

class _PartnerShopViewState extends ConsumerState<PartnerShopView> {
  String? _category;

  Future<void> _open(Map<String, dynamic> offer) async {
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.selectionClick();
    String url = offer['destination_url']?.toString() ?? '';
    try {
      final res = await ref.read(apiClientProvider).post(
        '/shop/offers/${offer['id']}/click',
        data: {'platform': kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android')},
      );
      url = (res.data as Map)['destination_url']?.toString() ?? url;
    } catch (_) {
      // Counting the click is best-effort; still open the partner store.
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open the partner store.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final offers = ref.watch(shopOffersProvider(_category));
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Shop', style: AppTypography.headingSmall.copyWith(color: p.text)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(shopOffersProvider(_category)),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
          children: [
            Text(
              'Hand-picked deals from our partners. You buy on their store — REPSI never asks for payment.',
              style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
                itemBuilder: (_, i) {
                  final (key, label) = _categories[i];
                  return ChoiceChip(
                    label: Text(label),
                    selected: _category == key,
                    onSelected: (_) => setState(() => _category = key),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            offers.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => _Message(
                icon: LucideIcons.wifiOff,
                text: 'Could not load offers.',
                action: RepsiButton(
                  text: 'Retry',
                  variant: RepsiButtonVariant.outline,
                  onPressed: () => ref.invalidate(shopOffersProvider(_category)),
                ),
              ),
              data: (items) => items.isEmpty
                  ? const _Message(icon: LucideIcons.shoppingBag, text: 'No partner offers here yet. Check back soon.')
                  : Column(children: [for (final o in items) _OfferCard(offer: o, onOpen: () => _open(o))]),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  final Map<String, dynamic> offer;
  final VoidCallback onOpen;

  const _OfferCard({required this.offer, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final image = offer['image_url']?.toString();
    final coupon = offer['coupon_code']?.toString();
    final price = offer['price_label']?.toString();
    return RepsiCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: EdgeInsets.zero,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image != null && image.startsWith('https://'))
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: p.surfaceSubtle),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offer['disclosure']?.toString() ?? 'Sponsored',
                  style: AppTypography.caption.copyWith(color: p.textMuted, letterSpacing: 0.3),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(offer['title']?.toString() ?? '', style: AppTypography.headingSmall.copyWith(color: p.text)),
                const SizedBox(height: 2),
                Text(offer['partner_name']?.toString() ?? '', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                if ((offer['description']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(offer['description'].toString(), style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                ],
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    if (price != null && price.isNotEmpty)
                      Text(price, style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    if (coupon != null && coupon.isNotEmpty)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: coupon));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied code $coupon')));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: p.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.ticket, size: 14, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(coupon, style: AppTypography.caption.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                RepsiButton(
                  text: 'Visit store',
                  isFullWidth: true,
                  trailingIcon: const Icon(LucideIcons.externalLink, size: 16),
                  onPressed: onOpen,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;

  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(icon, size: 36, color: p.textMuted),
          const SizedBox(height: AppSpacing.md),
          Text(text, textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          if (action != null) ...[const SizedBox(height: AppSpacing.md), action!],
        ],
      ),
    );
  }
}
