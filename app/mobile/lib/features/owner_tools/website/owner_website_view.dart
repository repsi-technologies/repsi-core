import '../../../l10n/l10n.dart';
import '../../../core/providers/smooth_cache.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../auth/providers/auth_provider.dart';
import '../../coaching/data/coaching_api.dart';
import '../../coaching/data/coaching_models.dart';
import '../../gym_admin/data/gym_admin_repository.dart';
import '../settings/owner_tool_ui.dart';
import 'owner_website_api.dart';
import '../../../app/theme/app_spacing.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

/// Trainers shown on the site: the gym's active trainers (same call as the web builder, GET /trainers).
final _siteTrainersProvider =
    FutureProvider.autoDispose<List<CoachProfile>>((ref) => (ref..smooth()).watch(coachingApiProvider).gymTrainers());

class _Template {
  const _Template(this.id, this.name, this.category, this.accent, this.dark);
  final String id;
  final String name;
  final String category;
  final String accent;
  final bool dark;
}

// Same ids and accents as the web builder (app/web/app/(workspace)/[workspace]/website/page.tsx).
const _templates = [
  _Template('modern-fitness', 'Modern Fitness', 'Commercial gym', '#E25822', true),
  _Template('clean-studio', 'Clean Studio', 'Boutique studio', '#0EA5E9', false),
  _Template('premium-gym', 'Premium Gym', 'Luxury fitness', '#EAB308', true),
  _Template('sports-club', 'Sports Club', 'Athletics', '#2563EB', true),
  _Template('personal-trainer', 'Personal Coaching', 'Individual trainer', '#8B5CF6', true),
  _Template('womens-fitness', "Women's Fitness", 'Wellness', '#EC4899', false),
];

const _brandColors = ['#E25822', '#16A34A', '#EAB308', '#2563EB', '#DC2626', '#0EA5E9', '#8B5CF6', '#EC4899'];

Color _hex(String hex, [Color fallback = AppColors.primary]) {
  final h = hex.replaceAll('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? fallback : Color(v);
}

/// Gym website builder on the phone: a form editor with collapsible sections, a publish switch,
/// address check and a link to the live site.
class OwnerWebsiteView extends ConsumerStatefulWidget {
  const OwnerWebsiteView({super.key});

  @override
  ConsumerState<OwnerWebsiteView> createState() => _OwnerWebsiteViewState();
}

class _OwnerWebsiteViewState extends ConsumerState<OwnerWebsiteView> {
  final _editorKey = GlobalKey<_EditorState>();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final site = ref.watch(ownerWebsiteProvider);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Website', style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          if (site.hasValue)
            IconButton(
              tooltip: 'View site',
              icon: const Icon(LucideIcons.externalLink, size: 20),
              onPressed: () => _openSite(context, site.value!.publicUrl),
            ),
        ],
      ),
      body: site.when(
        skipLoadingOnRefresh: true,
        loading: () => const OwnerSkeletonPage(cards: 4),
        error: (e, _) => RepsiErrorState(
          message: ownerErrorText(e, 'Could not load your website.'),
          onRetry: () => ref.invalidate(ownerWebsiteProvider),
        ),
        data: (s) => _Editor(key: _editorKey, site: s),
      ),
    );
  }
}

Future<void> _openSite(BuildContext context, Uri url) async {
  final ok = await launchUrl(url, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  if (!ok && context.mounted) showOwnerSnack(context, 'Could not open the browser.', error: true);
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.site});
  final GymWebsite site;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _form = GlobalKey<FormState>();
  late GymWebsite _site = widget.site;

  late final _title = TextEditingController();
  late final _tagline = TextEditingController();
  late final _about = TextEditingController();
  late final _phone = TextEditingController();
  late final _email = TextEditingController();
  late final _address = TextEditingController();
  late final _hours = TextEditingController();
  late final _seoTitle = TextEditingController();
  late final _seoDescription = TextEditingController();
  late final _assistantName = TextEditingController();
  late final _assistantWelcome = TextEditingController();
  late final _assistantWhatsapp = TextEditingController();
  late final _slug = TextEditingController();

  late String _template;
  late String _color;
  late bool _assistantEnabled;
  List<WebsiteSection>? _sections;
  int _sectionsGeneration = 0; // bumped when _sections is replaced, so section editors rebuild their fields

  bool _dirty = false;
  bool _saving = false;
  bool _publishing = false;

  // Address check
  Timer? _slugDebounce;
  bool? _slugAvailable;
  bool _slugChecking = false;
  String? _slugMessage;
  bool _savingSlug = false;

  List<TextEditingController> get _fields => [
        _title, _tagline, _about, _phone, _email, _address, _hours,
        _seoTitle, _seoDescription, _assistantName, _assistantWelcome, _assistantWhatsapp,
      ];

  @override
  void initState() {
    super.initState();
    _reset(widget.site);
    for (final c in _fields) {
      c.addListener(_markDirty);
    }
  }

  void _reset(GymWebsite s) {
    _site = s;
    _title.text = s.title;
    _tagline.text = s.tagline ?? '';
    _about.text = s.aboutText ?? '';
    _phone.text = s.phone ?? '';
    _email.text = s.email ?? '';
    _address.text = s.address ?? '';
    _hours.text = s.openingHours ?? '';
    _seoTitle.text = s.seoTitle ?? '';
    _seoDescription.text = s.seoDescription ?? '';
    _assistantName.text = s.assistantName ?? '';
    _assistantWelcome.text = s.assistantWelcome ?? '';
    _assistantWhatsapp.text = s.assistantWhatsapp ?? '';
    _slug.text = s.subdomain;
    _template = s.templateId;
    _color = s.primaryColor;
    _assistantEnabled = s.assistantEnabled;
    _sections = s.sections;
    _sectionsGeneration++;
    _dirty = false;
  }

  void _markDirty() {
    if (!_dirty && mounted) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _slugDebounce?.cancel();
    for (final c in [..._fields, _slug]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _payload() => {
        'title': _title.text.trim(),
        'tagline': _tagline.text.trim(),
        'about_text': _about.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'address': _address.text.trim(),
        'opening_hours': _hours.text.trim(),
        'seo_title': _seoTitle.text.trim(),
        'seo_description': _seoDescription.text.trim(),
        'template_id': _template,
        'primary_color': _color,
        'assistant_enabled': _assistantEnabled,
        'assistant_name': _assistantName.text.trim(),
        'assistant_welcome': _assistantWelcome.text.trim(),
        'assistant_whatsapp': _assistantWhatsapp.text.trim(),
        if (_sections != null) 'sections_config': jsonEncode(_sections!.map((s) => s.raw).toList()),
      };

  Future<bool> _save({bool quiet = false}) async {
    if (!(_form.currentState?.validate() ?? false)) {
      showOwnerSnack(context, 'Fix the highlighted fields first.', error: true);
      return false;
    }
    setState(() => _saving = true);
    try {
      final updated = await ref.read(ownerWebsiteApiProvider).update(_payload());
      if (!mounted) return false;
      setState(() {
        _site = updated;
        _dirty = false;
        _saving = false;
      });
      if (!quiet) showOwnerSnack(context, 'Website saved');
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _saving = false);
      showOwnerSnack(context, ownerErrorText(e, 'Could not save your website.'), error: true);
      return false;
    }
  }

  Future<void> _togglePublish(bool publish) async {
    if (!publish) {
      final ok = await confirmOwnerAction(
        context,
        title: 'Take your website offline?',
        message: 'Visitors to repsi.app/${_site.subdomain} will no longer see your site or be able to send enquiries.',
        confirmLabel: 'Unpublish',
        destructive: true,
      );
      if (!ok) return;
    }
    if (publish && _dirty) {
      if (!await _save(quiet: true)) return;
    }
    if (!mounted) return;
    setState(() => _publishing = true);
    try {
      final updated = await ref.read(ownerWebsiteApiProvider).setPublished(publish);
      if (!mounted) return;
      setState(() {
        _site = updated;
        _publishing = false;
      });
      showOwnerSnack(context, publish ? 'Your website is live' : 'Website unpublished');
    } catch (e) {
      if (!mounted) return;
      setState(() => _publishing = false);
      showOwnerSnack(context, ownerErrorText(e, 'Could not change the publish state.'), error: true);
    }
  }

  void _onSlugChanged(String value) {
    _slugDebounce?.cancel();
    final clean = value.trim().toLowerCase();
    if (clean.isEmpty || clean == _site.subdomain.toLowerCase()) {
      setState(() {
        _slugAvailable = null;
        _slugChecking = false;
        _slugMessage = clean.isEmpty ? null : 'Current address';
      });
      return;
    }
    setState(() {
      _slugChecking = true;
      _slugAvailable = null;
      _slugMessage = 'Checking…';
    });
    _slugDebounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final res = await ref.read(ownerWebsiteApiProvider).checkSlug(clean);
        if (!mounted || _slug.text.trim().toLowerCase() != clean) return;
        setState(() {
          _slugChecking = false;
          _slugAvailable = res.available;
          _slugMessage = res.available ? 'Available' : (res.reason.isEmpty ? 'Not available' : res.reason);
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _slugChecking = false;
          _slugAvailable = false;
          _slugMessage = ownerErrorText(e, 'Could not check this address.');
        });
      }
    });
  }

  Future<void> _saveSlug() async {
    final clean = _slug.text.trim().toLowerCase();
    if (_slugAvailable != true || clean == _site.subdomain) return;
    final ok = await confirmOwnerAction(
      context,
      title: 'Change your address?',
      message: 'Your website and gym link move to repsi.app/$clean. The old link repsi.app/${_site.subdomain} '
          'stops working, so update any QR codes, posters or bios that use it.',
      confirmLabel: 'Change address',
    );
    if (!ok || !mounted) return;
    setState(() => _savingSlug = true);
    try {
      final updated = await ref.read(ownerWebsiteApiProvider).changeAddress(clean);
      // The server also renames the workspace slug: keep the app's active workspace in step.
      final auth = ref.read(authProvider);
      if (auth.activeWorkspaceId == updated.workspaceId) {
        await ref.read(authProvider.notifier).updateActiveWorkspace(updated.workspaceId, updated.subdomain);
      }
      if (!mounted) return;
      setState(() {
        _site = updated;
        _savingSlug = false;
        _slugAvailable = null;
        _slugMessage = 'Current address';
      });
      showOwnerSnack(context, 'Address changed to repsi.app/${updated.subdomain}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingSlug = false);
      showOwnerSnack(context, ownerErrorText(e, 'Could not change the address.'), error: true);
    }
  }

  void _startSections() {
    setState(() {
      _sections = _defaultSections(_site);
      _sectionsGeneration++;
      _dirty = true;
    });
  }

  void _moveSection(int i, int delta) {
    final list = _sections!;
    final j = i + delta;
    if (j < 0 || j >= list.length) return;
    setState(() {
      final s = list.removeAt(i);
      list.insert(j, s);
      _dirty = true;
    });
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    return confirmOwnerAction(
      context,
      title: 'Discard changes?',
      message: 'You have unsaved website changes.',
      confirmLabel: 'Discard',
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard()) {
          setState(() => _dirty = false);
          navigator.pop();
        }
      },
      child: Column(children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              if (!await _confirmDiscard()) return;
              final fresh = await ref.refresh(ownerWebsiteProvider.future);
              if (mounted) setState(() => _reset(fresh));
            },
            child: Form(
              key: _form,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  OwnerPageWidth(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _statusCard(p),
                      const SizedBox(height: 16),
                      _addressCard(p),
                      _brandCard(p),
                      _contactCard(p),
                      _sectionsCard(p),
                      const _SyncedContentCard(),
                      _seoCard(p),
                      _assistantCard(p),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
        _SaveBar(dirty: _dirty, saving: _saving, onSave: () => _save()),
      ]),
    );
  }

  // ── Status / publish ──
  Widget _statusCard(RepsiPalette p) {
    final live = _site.isPublished && !_site.blocked;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: live ? p.success.withValues(alpha: 0.4) : p.border),
        gradient: LinearGradient(
          colors: [(live ? p.success : _hex(_color)).withValues(alpha: 0.14), p.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OwnerPill(_site.blocked ? context.l10n.siteBlocked : live ? 'Live' : 'Draft',
                  tone: live ? OwnerPillTone.success : OwnerPillTone.neutral,
                  icon: live ? LucideIcons.globe : LucideIcons.eyeOff),
              const SizedBox(height: 8),
              Text('repsi.app/${_site.subdomain}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sectionHeading.copyWith(color: p.text, fontWeight: FontWeight.w800)),
              if (_site.customDomain != null)
                Text(_site.customDomain!, style: AppTypography.caption.copyWith(color: p.textMuted)),
            ]),
          ),
          _publishing
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)))
              : Column(children: [
                  Switch(
                    value: live,
                    activeTrackColor: p.success,
                    onChanged: _site.blocked ? null : _togglePublish,
                  ),
                  Text(live ? 'Published' : 'Publish', style: AppTypography.caption.copyWith(color: p.textMuted)),
                ]),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _Stat(icon: LucideIcons.eye, label: 'Views', value: '${_site.viewsCount}'),
          const SizedBox(width: 10),
          _Stat(icon: LucideIcons.userPlus, label: 'Enquiries', value: '${_site.leadsCount}'),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          RepsiButton(
            text: 'View site',
            size: RepsiButtonSize.small,
            leadingIcon: const Icon(LucideIcons.externalLink, size: 16, color: Colors.white),
            onPressed: () => _openSite(context, _site.publicUrl),
          ),
          RepsiButton(
            text: 'Copy link',
            size: RepsiButtonSize.small,
            variant: RepsiButtonVariant.outline,
            leadingIcon: Icon(LucideIcons.copy, size: 16, color: p.text),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _site.publicUrl.toString()));
              if (mounted) showOwnerSnack(context, 'Link copied');
            },
          ),
        ]),
        if (_site.blocked) ...[
          const SizedBox(height: 12),
          OwnerNotice([
            context.l10n.siteBlockedHint,
            if (_site.blockedReason != null) _site.blockedReason!,
            context.l10n.toolContact('contact@repsi.app'),
          ].join('\n')),
        ] else if (!live) ...[
          const SizedBox(height: 12),
          const OwnerNotice('Your site is not public yet. Turn on Publish when it looks right.'),
        ],
      ]),
    );
  }

  // ── Address ──
  Widget _addressCard(RepsiPalette p) {
    final changed = _slug.text.trim().toLowerCase() != _site.subdomain.toLowerCase();
    Widget? suffix;
    if (_slugChecking) {
      suffix = const Padding(
          padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)));
    } else if (_slugAvailable == true) {
      suffix = Icon(LucideIcons.circleCheck, size: 18, color: p.success);
    } else if (_slugAvailable == false) {
      suffix = Icon(LucideIcons.circleAlert, size: 18, color: p.error);
    }
    return _Collapsible(
      icon: LucideIcons.link,
      title: 'Website address',
      subtitle: 'repsi.app/${_site.subdomain}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RepsiTextField(
          controller: _slug,
          label: 'Address',
          hintText: 'your-gym',
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 14, right: 4),
            child: Text('repsi.app/', style: AppTypography.body.copyWith(color: p.textMuted)),
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9-]')),
            LengthLimitingTextInputFormatter(40),
          ],
          suffixIcon: suffix,
          onChanged: _onSlugChanged,
        ),
        if (_slugMessage != null) ...[
          const SizedBox(height: 6),
          Text(_slugMessage!,
              style: AppTypography.caption.copyWith(
                  color: _slugAvailable == true
                      ? p.successDark
                      : _slugAvailable == false
                          ? p.errorDark
                          : p.textMuted)),
        ],
        const SizedBox(height: 6),
        Text('3–40 lowercase letters, numbers or hyphens. This is also your gym link in the app.',
            style: AppTypography.caption.copyWith(color: p.textMuted)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: RepsiButton(
            text: 'Update address',
            size: RepsiButtonSize.small,
            variant: RepsiButtonVariant.secondary,
            isLoading: _savingSlug,
            onPressed: changed && _slugAvailable == true && !_savingSlug ? _saveSlug : null,
          ),
        ),
      ]),
    );
  }

  // ── Brand ──
  Widget _brandCard(RepsiPalette p) => _Collapsible(
        icon: LucideIcons.sparkles,
        title: 'Brand & template',
        subtitle: _templates.firstWhere((t) => t.id == _template, orElse: () => _templates.first).name,
        initiallyExpanded: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepsiTextField(
            controller: _title,
            label: 'Site title',
            textCapitalization: TextCapitalization.words,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return 'Enter a title';
              if (t.length > 120) return 'Keep it under 120 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _tagline,
            label: 'Tagline',
            hintText: 'Train smarter. Get stronger.',
            validator: (v) => (v ?? '').trim().length > 200 ? 'Keep it under 200 characters' : null,
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _about,
            label: 'About your gym',
            maxLines: 5,
            minLines: 3,
            validator: (v) => (v ?? '').trim().length > 3000 ? 'Keep it under 3000 characters' : null,
          ),
          const SizedBox(height: 18),
          Text('Template', style: AppTypography.labelLarge.copyWith(color: p.text)),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 640 ? 3 : 2;
            final w = (c.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final t in _templates)
                SizedBox(
                  width: w,
                  child: _TemplateTile(
                    template: t,
                    selected: t.id == _template,
                    onTap: () => setState(() {
                      _template = t.id;
                      _color = t.accent;
                      _dirty = true;
                    }),
                  ),
                ),
            ]);
          }),
          const SizedBox(height: 18),
          Text('Brand colour', style: AppTypography.labelLarge.copyWith(color: p.text)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final hex in {..._brandColors, _color.toUpperCase()})
              Semantics(
                button: true,
                selected: hex.toUpperCase() == _color.toUpperCase(),
                label: 'Colour $hex',
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  onTap: () => setState(() {
                    _color = hex;
                    _dirty = true;
                  }),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _hex(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: hex.toUpperCase() == _color.toUpperCase() ? p.text : Colors.transparent, width: 2.5),
                    ),
                    child: hex.toUpperCase() == _color.toUpperCase()
                        ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                        : null,
                  ),
                ),
              ),
          ]),
        ]),
      );

  // ── Contact ──
  Widget _contactCard(RepsiPalette p) => _Collapsible(
        icon: LucideIcons.mapPin,
        title: 'Contact & hours',
        subtitle: 'Shown in the footer and contact section.',
        child: Column(children: [
          RepsiTextField(
            controller: _phone,
            label: 'Phone',
            keyboardType: TextInputType.phone,
            prefixIcon: const Icon(LucideIcons.phone, size: 18),
            validator: (v) {
              final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
              return (v ?? '').trim().isEmpty || (d.length >= 7 && d.length <= 15) ? null : 'Enter a valid phone number';
            },
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _email,
            label: 'Email',
            keyboardType: TextInputType.emailAddress,
            prefixIcon: const Icon(LucideIcons.mail, size: 18),
            validator: (v) {
              final t = (v ?? '').trim();
              return t.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Enter a valid email';
            },
          ),
          const SizedBox(height: 14),
          RepsiTextField(controller: _address, label: 'Address', maxLines: 2, minLines: 1),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _hours,
            label: 'Opening hours',
            hintText: 'Mon–Sat 6 AM–10 PM · Sun 7 AM–1 PM',
            prefixIcon: const Icon(LucideIcons.clock, size: 18),
          ),
        ]),
      );

  // ── Page sections ──
  Widget _sectionsCard(RepsiPalette p) {
    final sections = _sections;
    return _Collapsible(
      icon: LucideIcons.listChecks,
      title: 'Page sections',
      subtitle: sections == null ? 'Default layout' : '${sections.where((s) => s.enabled).length} of ${sections.length} shown',
      child: sections == null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                'Your site uses the standard layout: hero, about, plans, trainers and contact. '
                'Customise to edit the text of each section, hide sections or change their order.',
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: RepsiButton(
                  text: 'Customise sections',
                  size: RepsiButtonSize.small,
                  variant: RepsiButtonVariant.outline,
                  leadingIcon: Icon(LucideIcons.slidersHorizontal, size: 16, color: p.text),
                  onPressed: _startSections,
                ),
              ),
            ])
          : Column(children: [
              for (var i = 0; i < sections.length; i++)
                _SectionEditor(
                  key: ValueKey('$_sectionsGeneration-${sections[i].id.isEmpty ? 'section-$i' : sections[i].id}'),
                  section: sections[i],
                  isFirst: i == 0,
                  isLast: i == sections.length - 1,
                  onChanged: _markDirty,
                  onToggle: (v) => setState(() {
                    sections[i].enabled = v;
                    _dirty = true;
                  }),
                  onUp: () => _moveSection(i, -1),
                  onDown: () => _moveSection(i, 1),
                ),
            ]),
    );
  }

  // ── SEO ──
  Widget _seoCard(RepsiPalette p) => _Collapsible(
        icon: LucideIcons.search,
        title: 'Search engines (SEO)',
        subtitle: 'How your gym appears on Google.',
        child: Column(children: [
          RepsiTextField(
            controller: _seoTitle,
            label: 'Search title',
            hintText: _title.text,
            validator: (v) => (v ?? '').trim().length > 70 ? 'Search engines show about 60 characters' : null,
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _seoDescription,
            label: 'Search description',
            maxLines: 3,
            minLines: 2,
            validator: (v) => (v ?? '').trim().length > 180 ? 'Keep it under 160 characters' : null,
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _seoDescription,
              builder: (_, v, __) => Text('${v.text.trim().length}/160',
                  style: AppTypography.caption.copyWith(color: v.text.trim().length > 160 ? p.warningDark : p.textMuted)),
            ),
          ),
        ]),
      );

  // ── Assistant ──
  Widget _assistantCard(RepsiPalette p) => _Collapsible(
        icon: LucideIcons.botMessageSquare,
        title: 'Gym assistant',
        subtitle: _assistantEnabled ? 'On' : 'Off',
        child: Column(children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _assistantEnabled,
            activeTrackColor: AppColors.primary,
            title: Text('Show the chat assistant', style: AppTypography.body.copyWith(color: p.text)),
            subtitle: Text('Answers visitor questions about plans, timings and trials.',
                style: AppTypography.caption.copyWith(color: p.textMuted)),
            onChanged: (v) => setState(() {
              _assistantEnabled = v;
              _dirty = true;
            }),
          ),
          if (_assistantEnabled) ...[
            const SizedBox(height: 8),
            RepsiTextField(controller: _assistantName, label: 'Assistant name', hintText: 'Gym Assistant'),
            const SizedBox(height: 14),
            RepsiTextField(controller: _assistantWelcome, label: 'Welcome message', maxLines: 2, minLines: 1),
            const SizedBox(height: 14),
            RepsiTextField(
              controller: _assistantWhatsapp,
              label: 'WhatsApp number for hand-off',
              hintText: '+91 98765 43210',
              keyboardType: TextInputType.phone,
              validator: (v) {
                final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                return (v ?? '').trim().isEmpty || (d.length >= 7 && d.length <= 15) ? null : 'Enter a valid number';
              },
            ),
          ],
        ]),
      );
}

/// Starting sections when a site has none saved yet, filled from the site's own details
/// (same structure as the web builder's defaults, without sample testimonials).
List<WebsiteSection> _defaultSections(GymWebsite s) => [
      WebsiteSection({
        'id': 'hero', 'type': 'hero', 'title': 'Hero Banner', 'enabled': true, 'layout': 'layout-1',
        'bgType': 'image', 'overlayOpacity': 65,
        'content': {
          'headline': s.tagline ?? s.title,
          'subheadline': '',
          'primaryBtnText': 'Book Free Trial', 'primaryBtnUrl': '#contact',
          'secondaryBtnText': 'Explore Plans', 'secondaryBtnUrl': '#plans',
        },
      }),
      WebsiteSection({
        'id': 'about', 'type': 'about', 'title': 'About Facility', 'enabled': true, 'layout': 'layout-2',
        'bgType': 'color', 'overlayOpacity': 40,
        'content': {'title': 'About ${s.title}', 'description': s.aboutText ?? ''},
      }),
      WebsiteSection({
        'id': 'plans', 'type': 'memberships', 'title': 'Membership Plans', 'enabled': true, 'layout': 'layout-1',
        'bgType': 'color', 'overlayOpacity': 0,
        'content': {'title': 'Membership plans', 'subtitle': ''},
      }),
      WebsiteSection({
        'id': 'trainers', 'type': 'trainers', 'title': 'Trainers & Coaches', 'enabled': true, 'layout': 'layout-1',
        'bgType': 'color', 'overlayOpacity': 0,
        'content': {'title': 'Meet our coaches', 'subtitle': ''},
      }),
      WebsiteSection({
        'id': 'contact', 'type': 'contact', 'title': 'Location & Hours', 'enabled': true, 'layout': 'layout-1',
        'bgType': 'color', 'overlayOpacity': 0,
        'content': {
          'title': 'Visit us',
          'address': s.address ?? '',
          'phone': s.phone ?? '',
          'email': s.email ?? '',
          'hours': s.openingHours ?? '',
        },
      }),
    ];

String _humanize(String key) {
  final spaced = key
      .replaceAllMapped(RegExp(r'([a-z])([A-Z0-9])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .replaceAll(' Btn ', ' button ')
      .replaceAll(RegExp(r'\bBtn\b'), 'Button');
  if (spaced.isEmpty) return key;
  return spaced[0].toUpperCase() + spaced.substring(1).toLowerCase().replaceAll('url', 'link');
}

const _longKeys = {'description', 'subheadline', 'subtitle', 'quote1', 'quote2', 'quote3', 'text', 'body'};

IconData _sectionIcon(String type) => switch (type) {
      'hero' => LucideIcons.image,
      'about' => LucideIcons.info,
      'memberships' => LucideIcons.creditCard,
      'trainers' => LucideIcons.users,
      'testimonials' => LucideIcons.messageSquare,
      'contact' => LucideIcons.mapPin,
      _ => LucideIcons.fileText,
    };

class _SectionEditor extends StatefulWidget {
  const _SectionEditor({
    super.key,
    required this.section,
    required this.isFirst,
    required this.isLast,
    required this.onChanged,
    required this.onToggle,
    required this.onUp,
    required this.onDown,
  });

  final WebsiteSection section;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onChanged;
  final ValueChanged<bool> onToggle;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  State<_SectionEditor> createState() => _SectionEditorState();
}

class _SectionEditorState extends State<_SectionEditor> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    widget.section.content.forEach((k, v) {
      if (v is String) {
        final c = TextEditingController(text: v);
        c.addListener(() {
          widget.section.content[k] = c.text;
          widget.onChanged();
        });
        _controllers[k] = c;
      }
    });
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.section;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: s.enabled ? p.surface : p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: p.borderLight),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.only(left: 12, right: 4),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusLg))),
          leading: Icon(_sectionIcon(s.type), size: 18, color: s.enabled ? AppColors.primary : p.textMuted),
          title: Text(s.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body.copyWith(
                  color: s.enabled ? p.text : p.textMuted, fontWeight: FontWeight.w600)),
          subtitle: Text(s.enabled ? 'Shown' : 'Hidden', style: AppTypography.caption.copyWith(color: p.textMuted)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Move up',
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.chevronUp, size: 18),
              onPressed: widget.isFirst ? null : widget.onUp,
            ),
            IconButton(
              tooltip: 'Move down',
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.chevronDown, size: 18),
              onPressed: widget.isLast ? null : widget.onDown,
            ),
            Switch(value: s.enabled, activeTrackColor: AppColors.primary, onChanged: widget.onToggle),
          ]),
          children: [
            if (_controllers.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  s.type == 'memberships' || s.type == 'trainers'
                      ? 'Filled automatically from your gym.'
                      : 'This section has no text to edit here.',
                  style: AppTypography.caption.copyWith(color: p.textMuted),
                ),
              ),
            for (final e in _controllers.entries) ...[
              RepsiTextField(
                controller: e.value,
                label: _humanize(e.key),
                maxLines: _longKeys.contains(e.key) ? 4 : 1,
                minLines: 1,
                shakeOnError: false,
              ),
              const SizedBox(height: 12),
            ],
            if (s.type == 'memberships' || s.type == 'trainers')
              OwnerNotice(s.type == 'memberships'
                  ? 'Plans are listed from your active membership plans.'
                  : 'Coaches are listed from your active trainers.'),
          ],
        ),
      ),
    );
  }
}

/// Read-only view of what the site pulls in from the gym: active plans and trainers.
class _SyncedContentCard extends ConsumerWidget {
  const _SyncedContentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final plans = ref.watch(gymPlansProvider);
    final trainers = ref.watch(_siteTrainersProvider);

    Widget loadingRow() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: RepsiSkeleton(height: 44, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
        );

    return _Collapsible(
      icon: LucideIcons.refreshCw,
      title: 'Plans & coaches on your site',
      subtitle: 'Synced from your gym automatically.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Membership plans', style: AppTypography.labelLarge.copyWith(color: p.text)),
        const SizedBox(height: 6),
        plans.when(
          loading: loadingRow,
          error: (e, _) => OwnerNotice(ownerErrorText(e, 'Could not load plans.'), tone: OwnerPillTone.error),
          data: (all) {
            final active = all.where((x) => x.isActive).toList();
            if (active.isEmpty) {
              return const OwnerNotice('No active plans yet. Add plans under Membership plans to show prices.',
                  tone: OwnerPillTone.warning);
            }
            return Column(children: [
              for (final plan in active)
                _SyncedRow(
                  icon: LucideIcons.creditCard,
                  title: plan.name,
                  subtitle: '${plan.durationMonths} ${plan.durationMonths == 1 ? 'month' : 'months'}',
                  trailing: _money.format(plan.price),
                ),
            ]);
          },
        ),
        const SizedBox(height: 14),
        Text('Coaches', style: AppTypography.labelLarge.copyWith(color: p.text)),
        const SizedBox(height: 6),
        trainers.when(
          loading: loadingRow,
          error: (e, _) => OwnerNotice(ownerErrorText(e, 'Could not load trainers.'), tone: OwnerPillTone.error),
          data: (list) => list.isEmpty
              ? const OwnerNotice('No active trainers yet. Coaches you add appear here.')
              : Column(children: [
                  for (final t in list)
                    _SyncedRow(icon: LucideIcons.user, title: t.name, subtitle: t.specialization ?? 'Coach'),
                ]),
        ),
      ]),
    );
  }
}

class _SyncedRow extends StatelessWidget {
  const _SyncedRow({required this.icon, required this.title, required this.subtitle, this.trailing});
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
          child: Icon(icon, size: 16, color: p.textSecondary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
            Text(subtitle, style: AppTypography.caption.copyWith(color: p.textMuted)),
          ]),
        ),
        if (trailing != null) Text(trailing!, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: Border.all(color: p.borderLight)),
        child: Row(children: [
          Icon(icon, size: 16, color: p.textMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: AppTypography.caption.copyWith(color: p.textMuted))),
          Text(value, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template, required this.selected, required this.onTap});
  final _Template template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = _hex(template.accent);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: selected ? accent : p.borderLight, width: selected ? 2 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              height: 54,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
                gradient: LinearGradient(colors: template.dark
                    ? [AppColors.ink, accent.withValues(alpha: 0.6)]
                    : [AppColors.surfaceSubtle, accent.withValues(alpha: 0.35)]),
              ),
              alignment: Alignment.topRight,
              padding: const EdgeInsets.all(6),
              child: selected
                  ? Container(
                      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(3),
                      child: const Icon(LucideIcons.check, size: 12, color: Colors.white),
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(template.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                Text(template.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: p.textMuted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// An expandable card: icon + title header, content revealed on tap.
class _Collapsible extends StatelessWidget {
  const _Collapsible({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
    this.initiallyExpanded = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: p.cardBorder,
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          maintainState: true,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusTile))),
          tilePadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          title: Text(title, style: AppTypography.sectionHeading.copyWith(color: p.text)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
          children: [child],
        ),
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.dirty, required this.saving, required this.onSave});
  final bool dirty;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      child: !dirty && !saving
          ? const SizedBox(width: double.infinity)
          : Container(
              decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.border))),
              child: SafeArea(
                top: false,
                child: OwnerPageWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(children: [
                      Icon(LucideIcons.pencil, size: 16, color: p.textMuted),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Unsaved changes', style: AppTypography.bodySmall.copyWith(color: p.textSecondary))),
                      RepsiButton(
                        text: 'Save',
                        isLoading: saving,
                        onPressed: saving ? null : onSave,
                        leadingIcon: const Icon(LucideIcons.check, size: 18, color: Colors.white),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
    );
  }
}
