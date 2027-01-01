import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../widgets/ai_age.dart';

/// "Connect your own AI": a Gemini key or any OpenAI-compatible endpoint (OpenAI, Groq,
/// OpenRouter, Together, DeepSeek…). The key goes to Repsi's server once, encrypted, and is never
/// shown again; the coach, meal photos and suggestions then use it instead of shared limits.
class AiConnectionView extends ConsumerStatefulWidget {
  const AiConnectionView({super.key});

  @override
  ConsumerState<AiConnectionView> createState() => _AiConnectionViewState();
}

class _Preset {
  final String label;
  final String provider;
  final String? url;
  final String model;
  final String keyHelp;
  const _Preset(this.label, this.provider, this.url, this.model, this.keyHelp);
}

const _presets = [
  _Preset('Google Gemini · free', 'gemini', null, 'gemini-2.5-flash', 'Free key: aistudio.google.com → Get API key. Reads meal photos.'),
  _Preset('Groq · free', 'openai_compatible', 'https://api.groq.com/openai/v1', 'llama-3.3-70b-versatile',
      'Free key: console.groq.com → API keys. Very fast. For meal photos use meta-llama/llama-4-scout-17b-16e-instruct.'),
  _Preset('OpenRouter · free models', 'openai_compatible', 'https://openrouter.ai/api/v1', 'meta-llama/llama-3.3-70b-instruct:free',
      'Free key: openrouter.ai → Keys. Any model ending in ":free" costs nothing.'),
  _Preset('Cerebras · free', 'openai_compatible', 'https://api.cerebras.ai/v1', 'llama-3.3-70b',
      'Free key: cloud.cerebras.ai → API keys. Text only (no meal photos).'),
  _Preset('Mistral · free tier', 'openai_compatible', 'https://api.mistral.ai/v1', 'mistral-small-latest',
      'Free "Experiment" plan: console.mistral.ai → API keys. For meal photos use pixtral-12b-2409.'),
  _Preset('OpenAI', 'openai_compatible', 'https://api.openai.com/v1', 'gpt-4o-mini', 'Paid: platform.openai.com → API keys'),
  _Preset('Other (OpenAI-compatible)', 'openai_compatible', '', '', 'Any endpoint that speaks /chat/completions'),
];

class _AiConnectionViewState extends ConsumerState<AiConnectionView> {
  Map<String, dynamic>? _current;
  bool _loading = true;
  bool _busy = false;
  String? _message;
  bool _messageOk = false;
  int _preset = 0;
  final _key = TextEditingController();
  final _url = TextEditingController();
  final _model = TextEditingController(text: _presets.first.model);
  bool _showKey = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _key.dispose();
    _url.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(apiClientProvider).get(ApiEndpoints.aiConnection);
      final data = Map<String, dynamic>.from(res.data as Map);
      setState(() {
        _current = data['connected'] == true ? data : null;
        if (_current != null) {
          _model.text = _current!['model']?.toString() ?? '';
          _url.text = _current!['base_url']?.toString() ?? '';
          final i = _presets.indexWhere((p) =>
              p.provider == _current!['provider'] && (p.url == null || p.url == _current!['base_url']));
          _preset = i < 0 ? _presets.length - 1 : i;
        }
      });
    } catch (_) {
      // Offline or older server: show the empty form.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _choose(int i) {
    setState(() {
      _preset = i;
      final p = _presets[i];
      if (p.model.isNotEmpty) _model.text = p.model;
      _url.text = p.url ?? '';
      _message = null;
    });
  }

  String _err(Object e) => e is DioException ? ApiError.fromDioException(e).message : e.toString();

  Future<void> _save() async {
    final p = _presets[_preset];
    if (_current == null && _key.text.trim().length < 8) {
      setState(() {
        _message = 'Paste your API key.';
        _messageOk = false;
      });
      return;
    }
    final access = await askAiAge(context, ref);
    if (!mounted || access == AiAccess.unanswered) return;
    if (access == AiAccess.under18) {
      setState(() {
        _message = context.l10n.aiAdultsOnly;
        _messageOk = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final api = ref.read(apiClientProvider);
    try {
      await api.put(ApiEndpoints.aiConnection, data: {
        'provider': p.provider,
        'model': _model.text.trim(),
        if (_key.text.trim().isNotEmpty) 'api_key': _key.text.trim(),
        if (p.provider == 'openai_compatible') 'base_url': _url.text.trim(),
        'is_enabled': true,
      });
      final test = await api.post(ApiEndpoints.aiConnectionTest);
      final t = Map<String, dynamic>.from(test.data as Map);
      _key.clear();
      setState(() {
        _current = t['connected'] == true ? t : _current;
        _message = t['message']?.toString();
        _messageOk = t['ok'] == true;
      });
    } catch (e) {
      setState(() {
        _message = _err(e);
        _messageOk = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.aiConnection);
      setState(() {
        _current = null;
        _message = 'Disconnected. Repsi\'s built-in AI is used again.';
        _messageOk = true;
      });
    } catch (e) {
      setState(() => _message = _err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final preset = _presets[_preset];
    final connected = _current != null;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(backgroundColor: p.background, title: const Text('Connect your own AI')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                DashCard(
                  child: Row(children: [
                    DashIconBox(icon: connected ? LucideIcons.plugZap : LucideIcons.key),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(connected ? 'Using your ${_current!['model']}' : 'Using Repsi\'s built-in AI',
                            style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          connected
                              ? 'Key ending ••${_current!['key_hint']}. Coach answers and meal photos use your key, with no daily limit from Repsi.'
                              : 'Free, with a daily limit. Connect Gemini, OpenAI or any compatible endpoint to use your own.',
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                Text('Provider', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (i, pr) in _presets.indexed)
                    ChoiceChip(
                      label: Text(pr.label),
                      selected: i == _preset,
                      showCheckmark: false,
                      selectedColor: AppColors.primary,
                      labelStyle: AppTypography.caption.copyWith(color: i == _preset ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
                      onSelected: (_) => _choose(i),
                    ),
                ]),
                const SizedBox(height: 16),
                if (preset.provider == 'openai_compatible') ...[
                  TextField(
                    controller: _url,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Endpoint URL', hintText: 'https://api.example.com/v1', prefixIcon: Icon(LucideIcons.link, size: 18)),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _model,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Model', prefixIcon: Icon(LucideIcons.cpu, size: 18)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _key,
                  obscureText: !_showKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: null, // never filled by the browser, which also keeps the box working after Show key
                  decoration: InputDecoration(
                    labelText: connected ? 'New API key (leave empty to keep the saved one)' : 'API key',
                    prefixIcon: const Icon(LucideIcons.keyRound, size: 18),
                    suffixIcon: IconButton(
                      tooltip: _showKey ? 'Hide key' : 'Show key',
                      icon: Icon(_showKey ? LucideIcons.eyeOff : LucideIcons.eye, size: 18),
                      onPressed: () => setState(() => _showKey = !_showKey),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(preset.keyHelp, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                const SizedBox(height: 4),
                Text(
                  'Your key is encrypted on Repsi\'s server and never shown again. You pay your provider for what you use.',
                  style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(_messageOk ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                        size: 18, color: _messageOk ? AppColors.success : AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_message!, style: AppTypography.bodySmall.copyWith(color: p.text))),
                  ]),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(LucideIcons.plugZap, size: 18),
                  label: Text(connected ? 'Save and test' : 'Connect and test'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                ),
                if (connected) ...[
                  const SizedBox(height: 8),
                  TextButton(onPressed: _busy ? null : _disconnect, child: const Text('Disconnect and use Repsi\'s AI')),
                ],
              ],
            ),
    );
  }
}
