import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_time.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../engine/activity_kind.dart';
import '../engine/polyline_codec.dart';
import '../widgets/activity_stats.dart';
import '../widgets/share_cards.dart';

/// Hands a finished PNG to the phone's share sheet (Instagram, WhatsApp, save to gallery…).
typedef ImageSharer = Future<void> Function(Uint8List png, String fileName, Rect? origin);

final imageSharerProvider = Provider<ImageSharer>((_) => (png, name, origin) async {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ));
    });

class ShareCard {
  const ShareCard(this.name, this.child, {this.transparent = false, this.hint});
  final String name;
  final Widget child;
  final bool transparent;
  final String? hint;
}

/// Pick a card, share it as a picture.
class ShareCardsView extends ConsumerStatefulWidget {
  const ShareCardsView({super.key, required this.cards, this.header});
  final List<ShareCard> cards;
  final Widget? header;

  @override
  ConsumerState<ShareCardsView> createState() => _ShareCardsViewState();
}

class _ShareCardsViewState extends ConsumerState<ShareCardsView> {
  final _pages = PageController();
  final _keys = <int, GlobalKey>{};
  int _index = 0;
  bool _busy = false;

  @override
  void didUpdateWidget(ShareCardsView old) {
    super.didUpdateWidget(old);
    if (_index >= widget.cards.length) _index = widget.cards.length - 1;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _share(BuildContext button) async {
    setState(() => _busy = true);
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final boundary = _keys[_index]!.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await ref.read(imageSharerProvider)(bytes!.buffer.asUint8List(), 'repsi-${widget.cards[_index].name.toLowerCase().replaceAll(' ', '-')}.png', origin);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not make the picture. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final card = widget.cards[_index];
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(backgroundColor: palette.background, title: Text('Share', style: AppTypography.heading.copyWith(color: palette.text))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(children: [
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: widget.cards.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: FittedBox(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: ColoredBox(
                          // Only a preview: the see-through card is saved without this grey.
                          color: widget.cards[i].transparent ? const Color(0xFF7A7A7A) : Colors.transparent,
                          child: RepaintBoundary(
                            key: _keys.putIfAbsent(i, GlobalKey.new),
                            child: MediaQuery.withNoTextScaling(child: SizedBox.fromSize(size: shareCardSize, child: widget.cards[i].child)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.cards.length > 1)
                Wrap(spacing: 8, children: [
                  for (var i = 0; i < widget.cards.length; i++)
                    ChoiceChip(
                      label: Text(widget.cards[i].name),
                      selected: _index == i,
                      showCheckmark: false,
                      selectedColor: palette.primarySoft,
                      side: BorderSide(color: _index == i ? AppColors.primary : palette.border),
                      onSelected: (_) => _pages.animateToPage(i, duration: const Duration(milliseconds: 220), curve: Curves.easeOut),
                    ),
                ]),
              if (widget.header != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: widget.header!),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(children: [
                  if (card.hint != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(card.hint!, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: palette.textSecondary)),
                    ),
                  Builder(
                    builder: (button) => RepsiButton(
                      text: 'Share picture',
                      leadingIcon: const Icon(LucideIcons.share2, size: 18),
                      isFullWidth: true,
                      isLoading: _busy,
                      onPressed: _busy ? null : () => _share(button),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The share screen for one activity.
class ActivityShareView extends StatefulWidget {
  const ActivityShareView({super.key, required this.activity, this.route = const []});
  final Map<String, dynamic> activity;
  final List<LatLngPair> route;

  @override
  State<ActivityShareView> createState() => _ActivityShareViewState();
}

class _ActivityShareViewState extends State<ActivityShareView> {
  bool _showRoute = true;

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final kind = ActivityKind.fromApi(a['activity_type']?.toString() ?? 'running', sessionType: a['session_type']?.toString());
    final started = parseApiDateTime(a['started_at']);
    // Never less than 200 m: a shared picture must not show where someone lives.
    final trimmed = trimRouteEnds(widget.route, math.max(200, a['hide_route_ends_m'] as num? ?? 200));
    final seconds = a['moving_seconds'] as num? ?? a['duration_seconds'] as num? ?? 0;
    final distance = a['distance_meters'] as num? ?? 0;
    final data = ShareCardData(
      title: a['title']?.toString() ?? kind.label,
      date: started == null ? '' : DateFormat('EEE, d MMM yyyy').format(started),
      distanceM: distance,
      seconds: seconds,
      pace: kind.showsPace ? ((a['avg_pace_sec_per_km'] as num?)?.toInt() ?? (distance > 0 ? (seconds / distance * 1000).round() : 0)) : null,
      speedKmh: (a['avg_speed_kmh'] as num?)?.toDouble() ?? (seconds > 0 ? distance / seconds * 3.6 : 0),
      route: _showRoute ? trimmed : const [],
      splits: [for (final s in (a['splits'] as List? ?? const []).whereType<Map>()) SplitRow.fromJson(Map<String, dynamic>.from(s))],
    );
    final hasBars = kind.showsPace && data.splits.where((s) => s.distance >= 999).length >= 2;
    return ShareCardsView(
      cards: [
        ShareCard('Sticker', RouteStickerCard(data: data), transparent: true, hint: 'See-through. Add it on top of your own photo in Instagram.'),
        if (hasBars) ShareCard('Pace', PaceBarsCard(data: data)),
        if (data.route.length >= 2) ShareCard('Route', RouteStoryCard(data: data)),
      ],
      header: trimmed.isEmpty
          ? null
          : SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _showRoute,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => setState(() => _showRoute = v),
              title: const Text('Show my route'),
              subtitle: const Text('Start and finish are left out.'),
            ),
    );
  }
}
