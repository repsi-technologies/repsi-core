import '../../../core/providers/smooth_cache.dart';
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

/// Sponsored partner offers. Repsi never takes payment here: tapping opens the partner's own store.
/// Key: "category|merchant|search|featured|page" (empty parts mean "any").
final shopOffersProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String?>((ref, key) async {
  ref.smooth();
  final parts = (key ?? '').split('|');
  String? part(int i) => parts.length > i && parts[i].isNotEmpty ? parts[i] : null;
  final res = await ref.watch(apiClientProvider).get(
        '/shop/offers',
        queryParameters: {
          if (part(0) != null) 'category': part(0),
          if (part(1) != null) 'merchant': part(1),
          if (part(2) != null) 'search': part(2),
          if (part(3) == '1') 'featured': true,
          if (part(4) != null) 'page': part(4),
          'page_size': _pageSize,
        },
      );
  final raw = res.data;
  return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];
});

const _pageSize = 40;

/// The categories and stores that have products. Null while unknown (offline, or an older server): show them all.
final shopFiltersProvider = FutureProvider.autoDispose<({Set<String> categories, Set<String> merchants})?>((ref) async {
  ref.smooth();
  try {
    final data = (await ref.watch(apiClientProvider).get('/shop/filters')).data as Map;
    Set<String> keys(String k) => {for (final v in (data[k] as Map).keys) v.toString()};
    return (categories: keys('categories'), merchants: keys('merchants'));
  } catch (_) {
    return null;
  }
});

/// Offers matched to the user's goal (from their personal fitness profile).
final shopRecommendedProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get('/shop/recommended');
  final items = (res.data is Map ? (res.data as Map)['items'] : null) as List? ?? const [];
  return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
});

const _categories = <(String?, String)>[
  (null, 'All'),
  ('protein', 'Protein'),
  ('creatine', 'Creatine'),
  ('supplements', 'Supplements'),
  ('pre_workout', 'Pre-workout'),
  ('smartwatches', 'Smartwatches'),
  ('accessories', 'Training accessories'),
  ('equipment', 'Equipment'),
  ('nutrition', 'Nutrition'),
  ('apparel', 'Apparel'),
];

const _merchants = <(String?, String)>[(null, 'All stores'), ('amazon', 'Amazon'), ('nutrabay', 'Nutrabay')];

class PartnerShopView extends ConsumerStatefulWidget {
  const PartnerShopView({super.key});

  @override
  ConsumerState<PartnerShopView> createState() => _PartnerShopViewState();
}

class _PartnerShopViewState extends ConsumerState<PartnerShopView> {
  String? _category;
  String? _merchant;
  String _search = '';
  bool _featured = false;
  int _pages = 1;
  final _searchCtrl = TextEditingController();

  String get _key => '${_category ?? ''}|${_merchant ?? ''}|$_search|${_featured ? '1' : ''}';

  /// A new search or filter starts at the first page again.
  void _filter(VoidCallback change) => setState(() {
        change();
        _pages = 1;
      });
  bool get _unfiltered => _category == null && _merchant == null && _search.isEmpty && !_featured;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _open(Map<String, dynamic> offer) async {
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.selectionClick();
    String url = offer['destination_url']?.toString() ?? '';
    try {
      final res = await ref.read(apiClientProvider).post(
        '/shop/offers/${offer['id']}/click',
        data: {'platform': kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android'), 'source': 'shop'},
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
    final offers = ref.watch(shopOffersProvider(_key));
    final more = [for (var i = 2; i <= _pages; i++) ref.watch(shopOffersProvider('$_key|$i'))];
    final has = ref.watch(shopFiltersProvider).valueOrNull;
    final categories = [
      for (final c in _categories)
        if (c.$1 == null || c.$1 == _category || has == null || has.categories.contains(c.$1)) c,
    ];
    final merchants = [
      for (final m in _merchants)
        if (m.$1 == null || m.$1 == _merchant || has == null || has.merchants.contains(m.$1)) m,
    ];
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Shop', style: AppTypography.headingSmall.copyWith(color: p.text)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(shopOffersProvider(_key));
          for (var i = 2; i <= _pages; i++) {
            ref.invalidate(shopOffersProvider('$_key|$i'));
          }
          ref.invalidate(shopFiltersProvider);
          ref.invalidate(shopRecommendedProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
          children: [
            Text(
              'Hand-picked deals from our partners. You buy on their store — Repsi never asks for payment.',
              style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search protein, creatine, watches…',
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
              ),
              onSubmitted: (v) => _filter(() => _search = v.trim()),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: [
              FilterChip(
                avatar: const Icon(LucideIcons.flame, size: 14),
                label: const Text('Featured deals'),
                selected: _featured,
                showCheckmark: false,
                onSelected: (v) => _filter(() => _featured = v),
              ),
              for (final (key, label) in merchants)
                ChoiceChip(
                  label: Text(label),
                  selected: _merchant == key,
                  showCheckmark: false,
                  onSelected: (_) => _filter(() => _merchant = key),
                ),
            ]),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
                itemBuilder: (_, i) {
                  final (key, label) = categories[i];
                  return ChoiceChip(
                    label: Text(label),
                    selected: _category == key,
                    onSelected: (_) => _filter(() => _category = key),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_unfiltered) _Recommended(onOpen: _open),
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
                  onPressed: () => ref.invalidate(shopOffersProvider(_key)),
                ),
              ),
              data: (first) {
                final items = [...first, for (final page in more) ...?page.valueOrNull];
                final last = more.isEmpty ? offers : more.last;
                return items.isEmpty
                  ? const _Message(icon: LucideIcons.shoppingBag, text: 'No partner offers here yet. Check back soon.')
                  : LayoutBuilder(builder: (context, c) {
                      final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
                      final w = (c.maxWidth - (cols - 1) * AppSpacing.md) / cols;
                      return Column(children: [
                        Wrap(spacing: AppSpacing.md, children: [
                          for (final o in items) SizedBox(width: w, child: _OfferCard(offer: o, onOpen: () => _open(o))),
                        ]),
                        if (last.hasError)
                          RepsiButton(
                            text: 'Could not load more. Try again',
                            variant: RepsiButtonVariant.outline,
                            isFullWidth: true,
                            onPressed: () => ref.invalidate(shopOffersProvider('$_key|$_pages')),
                          )
                        else if (last.isLoading || (last.valueOrNull?.length ?? 0) >= _pageSize)
                          RepsiButton(
                            text: 'Show more',
                            variant: RepsiButtonVariant.outline,
                            isFullWidth: true,
                            isLoading: last.isLoading,
                            onPressed: last.isLoading ? null : () => setState(() => _pages++),
                          ),
                      ]);
                    });
              },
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
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _Picture(image),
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
                if (offer['rating'] is num) ...[
                  const SizedBox(height: 4),
                  _Stars(rating: (offer['rating'] as num).toDouble(), count: (offer['rating_count'] as num?)?.toInt()),
                ],
                if (offer['merchant_disclosure'] != null) ...[
                  const SizedBox(height: 4),
                  Text(offer['merchant_disclosure'].toString(),
                      style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 10)),
                ],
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
                        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: coupon));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied code $coupon')));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: p.primarySoft,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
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

/// The whole product on white, as the partner shops photograph them.
class _Picture extends StatelessWidget {
  final String url;
  const _Picture(this.url);

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Image.network(
          url,
          fit: BoxFit.contain,
          // Partner shops don't let other sites read their pictures, only show them.
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
}

class _Stars extends StatelessWidget {
  final double rating;
  final int? count;
  const _Stars({required this.rating, this.count});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        Icon(rating >= i - 0.25 ? Icons.star_rounded : (rating >= i - 0.75 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: 16, color: AppColors.accentAmber),
      const SizedBox(width: 4),
      Text('${rating.toStringAsFixed(1)}${count != null && count! > 0 ? ' ($count)' : ''}',
          style: AppTypography.caption.copyWith(color: p.textSecondary)),
    ]);
  }
}

/// "Picked for your goal": horizontal row, hidden when there is nothing to recommend.
class _Recommended extends ConsumerWidget {
  final Future<void> Function(Map<String, dynamic>) onOpen;
  const _Recommended({required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final items = ref.watch(shopRecommendedProvider).valueOrNull ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Recommended for your goal', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpacing.sm),
      SizedBox(
        height: 210,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
          itemBuilder: (_, i) {
            final o = items[i];
            final img = o['image_url']?.toString() ?? '';
            return SizedBox(
              width: 170,
              child: RepsiCard(
                padding: EdgeInsets.zero,
                onTap: () => onOpen(o),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
                    child: SizedBox(
                      height: 100,
                      width: double.infinity,
                      child: img.startsWith('https://')
                          ? _Picture(img)
                          : Container(color: p.surfaceSubtle, child: Icon(LucideIcons.shoppingBag, color: p.textMuted)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o['title']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      if ((o['price_label']?.toString() ?? '').isNotEmpty)
                        Text(o['price_label'].toString(), style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w700)),
                      if (o['rating'] is num) _Stars(rating: (o['rating'] as num).toDouble()),
                    ]),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text('All deals', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpacing.sm),
    ]);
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
