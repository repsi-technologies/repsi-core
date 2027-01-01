import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';

final _adminOffersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get('/shop/admin/offers');
  return (res.data as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
});

final _adminShopStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get('/shop/admin/stats', queryParameters: {'days': 30});
  return Map<String, dynamic>.from(res.data as Map);
});

const _cats = ['protein', 'creatine', 'supplements', 'pre_workout', 'smartwatches', 'accessories', 'equipment', 'nutrition', 'apparel', 'gear', 'apps'];

/// Super admin: manage affiliate products (Amazon / Nutrabay / other), featured deals, coupons,
/// and record conversions/commission reported by the partner dashboards.
class AdminShopView extends ConsumerWidget {
  const AdminShopView({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Map<String, dynamic>? o]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _OfferForm(offer: o));
    if (saved == true) {
      ref.invalidate(_adminOffersProvider);
      ref.invalidate(_adminShopStatsProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final offers = ref.watch(_adminOffersProvider);
    final stats = ref.watch(_adminShopStatsProvider).valueOrNull;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: const Text('Shop products')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(_adminOffersProvider);
          ref.invalidate(_adminShopStatsProvider);
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
          if (stats != null)
            Wrap(spacing: 8, runSpacing: 8, children: [
              Chip(label: Text('Clicks (30d): ${stats['clicks']}')),
              Chip(label: Text('Conversions: ${stats['conversions'] ?? 0}')),
              Chip(label: Text('Commission: ₹${((stats['commission_total'] ?? 0) as num).toStringAsFixed(0)}')),
            ]),
          const SizedBox(height: 8),
          offers.when(
            loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('Could not load products: $e'),
            data: (items) => items.isEmpty
                ? const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No products yet. Add your first affiliate product.')))
                : Column(children: [
                    for (final o in items)
                      Card(
                        child: ListTile(
                          leading: (o['image_url']?.toString() ?? '').startsWith('https://')
                              ? Image.network(o['image_url'], width: 48, height: 48, fit: BoxFit.cover,
                                  // Partner shops don't let other sites read their pictures, only show them.
                                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined))
                              : const Icon(Icons.shopping_bag_outlined),
                          title: Text('${o['is_featured'] == true ? '★ ' : ''}${o['title']}',
                              style: TextStyle(decoration: o['is_active'] == true ? null : TextDecoration.lineThrough)),
                          subtitle: Text('${o['merchant']} · ${o['category']} · ${o['clicks'] ?? 0} clicks · ${o['conversions'] ?? 0} sales'),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: () => _edit(context, ref, o),
                        ),
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _OfferForm extends ConsumerStatefulWidget {
  final Map<String, dynamic>? offer;
  const _OfferForm({this.offer});
  @override
  ConsumerState<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends ConsumerState<_OfferForm> {
  late final Map<String, TextEditingController> _c;
  late String _merchant = widget.offer?['merchant']?.toString() ?? 'amazon';
  late String _category = _cats.contains(widget.offer?['category']) ? widget.offer!['category'] : 'protein';
  late bool _featured = widget.offer?['is_featured'] == true;
  late bool _active = widget.offer?['is_active'] != false;
  bool _saving = false;
  String? _error;

  static const _fields = {
    'title': 'Product title',
    'partner_name': 'Brand / partner',
    'destination_url': 'Affiliate link (https://)',
    'image_url': 'Image URL (https://)',
    'description': 'Description',
    'price_label': 'Price label, e.g. ₹1,999',
    'coupon_code': 'Coupon code',
    'rating': 'Rating 0-5',
    'rating_count': 'Rating count',
    'goal_tags': 'Goals, e.g. muscle_gain,weight_loss',
    'rank': 'Rank (lower = first)',
    'conversions': 'Conversions (from partner report)',
    'commission_total': 'Commission ₹ (from partner report)',
  };

  @override
  void initState() {
    super.initState();
    final o = widget.offer ?? const {};
    _c = {
      for (final k in _fields.keys)
        k: TextEditingController(
            text: k == 'goal_tags' ? ((o[k] as List?)?.join(',') ?? '') : (o[k]?.toString() ?? (k == 'rank' ? '100' : ''))),
    };
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = {
      'title': _t('title') ?? '',
      'partner_name': _t('partner_name') ?? (_merchant == 'nutrabay' ? 'Nutrabay' : 'Amazon'),
      'destination_url': _t('destination_url') ?? '',
      'image_url': _t('image_url'),
      'description': _t('description'),
      'price_label': _t('price_label'),
      'coupon_code': _t('coupon_code'),
      'rating': double.tryParse(_t('rating') ?? ''),
      'rating_count': int.tryParse(_t('rating_count') ?? ''),
      'goal_tags': _t('goal_tags'),
      'rank': int.tryParse(_t('rank') ?? '') ?? 100,
      'conversions': int.tryParse(_t('conversions') ?? '') ?? 0,
      'commission_total': double.tryParse(_t('commission_total') ?? '') ?? 0,
      'merchant': _merchant,
      'category': _category,
      'is_featured': _featured,
      'is_active': _active,
    };
    try {
      final api = ref.read(apiClientProvider);
      final id = widget.offer?['id'];
      if (id == null) {
        await api.post('/shop/admin/offers', data: body);
      } else {
        await api.put('/shop/admin/offers/$id', data: body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = e is ApiError ? e.message : 'Could not save. Check the links start with https://';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.offer == null ? 'Add product' : 'Edit product'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _merchant,
                  decoration: const InputDecoration(labelText: 'Store'),
                  items: const [
                    DropdownMenuItem(value: 'amazon', child: Text('Amazon')),
                    DropdownMenuItem(value: 'nutrabay', child: Text('Nutrabay')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) => setState(() => _merchant = v ?? 'other'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [for (final c in _cats) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => _category = v ?? 'protein'),
                ),
              ),
            ]),
            for (final e in _fields.entries)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: TextField(
                  controller: _c[e.key],
                  maxLines: e.key == 'description' ? 3 : 1,
                  decoration: InputDecoration(labelText: e.value),
                ),
              ),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Featured deal'), value: _featured,
                onChanged: (v) => setState(() => _featured = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Visible in shop'), value: _active,
                onChanged: (v) => setState(() => _active = v)),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
      ],
    );
  }
}
