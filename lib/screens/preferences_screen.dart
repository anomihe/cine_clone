import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../widgets/common.dart';
import '../brand.dart';

/// Creative preferences the script writer uses to personalise scripts.
class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => PreferencesScreenState();
}

class PreferencesScreenState extends State<PreferencesScreen> {
  static const _genres = [
    'Drama',
    'Comedy',
    'Documentary',
    'Sci-fi',
    'Fantasy',
    'Thriller',
    'Horror',
    'Romance',
    'Action',
    'Animation',
    'Commercial',
    'Music video',
  ];
  static const _styles = [
    'Cinematic',
    'Realistic',
    'Anime',
    'Noir',
    'Vintage film',
    'Minimalist',
    'Vibrant',
    'Dreamy',
    '3D render',
    'Handheld',
  ];
  static const _tones = [
    'Inspirational',
    'Dramatic',
    'Playful',
    'Dark',
    'Calm',
    'Suspenseful',
    'Informative',
  ];
  static const _pacings = ['Slow', 'Moderate', 'Fast'];

  Preferences? _prefs;
  String? _error;
  bool _saving = false;
  final _directives = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> refresh() => _load();

  @override
  void dispose() {
    _directives.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await context.read<AppApi>().preferences();
      if (!mounted) return;
      _directives.text = p.customDirectives ?? '';
      setState(() => _prefs = p);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    p.customDirectives = _directives.text.trim();
    setState(() => _saving = true);
    try {
      final saved = await context.read<AppApi>().updatePreferences(p);
      if (!mounted) return;
      setState(() => _prefs = saved);
      showMessage(context, 'Preferences saved');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Options plus anything already saved that is not in the preset list.
  List<String> _withSaved(List<String> options, Iterable<String> saved) => [
    ...options,
    ...saved.where(
      (s) => !options.any((o) => o.toLowerCase() == s.toLowerCase()),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = _prefs;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Creative preferences')),
      body: p == null
          ? (_error != null
                ? EmptyState(
                    icon: Icons.wifi_off,
                    title: 'Could not load preferences',
                    message: _error!,
                    action: FilledButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  )
                : const Center(child: CircularProgressIndicator()))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${AppBrand.name} uses these to shape every script it writes for you.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                _section('Favourite genres'),
                _multi(
                  _withSaved(_genres, p.favoriteGenres),
                  p.favoriteGenres,
                  (v) => setState(() => p.favoriteGenres = v),
                ),
                _section('Visual styles'),
                _multi(
                  _withSaved(_styles, p.visualStyles),
                  p.visualStyles,
                  (v) => setState(() => p.visualStyles = v),
                ),
                _section('Narrative tone'),
                _single(
                  _withSaved(_tones, [if (p.tone != null) p.tone!]),
                  p.tone,
                  (v) => setState(() => p.tone = v),
                ),
                _section('Pacing'),
                _single(
                  _withSaved(_pacings, [if (p.pacing != null) p.pacing!]),
                  p.pacing,
                  (v) => setState(() => p.pacing = v),
                ),
                _section('Typical scene length'),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: p.sceneDurationSec.clamp(2, 15).toDouble(),
                        min: 2,
                        max: 15,
                        divisions: 13,
                        label: '${p.sceneDurationSec}s',
                        onChanged: (v) =>
                            setState(() => p.sceneDurationSec = v.round()),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${p.sceneDurationSec}s',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                _section('Anything else'),
                TextField(
                  controller: _directives,
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText:
                        'For example: always end with a hopeful shot, avoid voice-over',
                  ),
                ),
                const SizedBox(height: 24),
                LoadingButton(
                  label: 'Save preferences',
                  loading: _saving,
                  onPressed: _save,
                ),
                if (p.scriptsGenerated > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Learned from ${p.scriptsGenerated} scripts so far.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Widget _multi(
    List<String> options,
    List<String> selected,
    ValueChanged<List<String>> onChanged,
  ) {
    bool isOn(String o) =>
        selected.any((s) => s.toLowerCase() == o.toLowerCase());
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          FilterChip(
            label: Text(o),
            selected: isOn(o),
            onSelected: (on) => onChanged(
              on
                  ? [...selected, o]
                  : selected
                        .where((s) => s.toLowerCase() != o.toLowerCase())
                        .toList(),
            ),
          ),
      ],
    );
  }

  Widget _single(
    List<String> options,
    String? selected,
    ValueChanged<String?> onChanged,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o),
            selected: selected?.toLowerCase() == o.toLowerCase(),
            onSelected: (on) => onChanged(on ? o : null),
          ),
      ],
    );
  }
}
