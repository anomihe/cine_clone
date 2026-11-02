import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Interactive word-by-word recovery phrase input.
/// Supports 12 or 24 individual word boxes, with clipboard paste detection.
class WordBoxPhraseInput extends StatefulWidget {
  const WordBoxPhraseInput({
    super.key,
    required this.onChanged,
    this.initialWordCount = 12,
  });

  final ValueChanged<String> onChanged;
  final int initialWordCount;

  @override
  State<WordBoxPhraseInput> createState() => WordBoxPhraseInputState();
}

class WordBoxPhraseInputState extends State<WordBoxPhraseInput> {
  late int _wordCount = widget.initialWordCount;
  bool _obscure = false;

  late final List<TextEditingController> _controllers = List.generate(
    24,
    (_) => TextEditingController(),
  );

  late final List<FocusNode> _focusNodes = List.generate(
    24,
    (_) => FocusNode(),
  );

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 24; i++) {
      _focusNodes[i].addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _notify() {
    final words = <String>[];
    for (var i = 0; i < _wordCount; i++) {
      final w = _controllers[i].text.trim().toLowerCase();
      if (w.isNotEmpty) words.add(w);
    }
    widget.onChanged(words.join(' '));
  }

  void _setWordCount(int count) {
    if (count == _wordCount) return;
    setState(() => _wordCount = count);
    _notify();
  }

  void _onWordChanged(int index, String value) {
    // Check if the user pasted multiple words into this box
    final clean = value.trim();
    if (clean.contains(' ') || clean.contains('\n') || clean.contains('\t')) {
      _distributeWords(clean, startIndex: index);
      return;
    }
    _notify();
  }

  void _distributeWords(String raw, {int startIndex = 0}) {
    // Strip numbered prefixes like "1. ", "1: ", commas, and split by whitespace
    final words = raw
        .replaceAll(RegExp(r'^\d+[\.\:\-\)]\s*', multiLine: true), '')
        .replaceAll(',', ' ')
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !RegExp(r'^\d+$').hasMatch(w))
        .toList();

    if (words.isEmpty) return;

    // Automatically set to 24 words if user pasted 24 words
    if (words.length >= 24 && _wordCount != 24) {
      _wordCount = 24;
    } else if (words.length <= 12 && words.isNotEmpty && startIndex == 0) {
      _wordCount = 12;
    }

    final targetCount = _wordCount;
    for (var i = 0; i < targetCount; i++) {
      if (startIndex == 0) {
        if (i < words.length) {
          _controllers[i].text = words[i];
        }
      } else {
        final srcIdx = i - startIndex;
        if (srcIdx >= 0 && srcIdx < words.length && i < 24) {
          _controllers[i].text = words[srcIdx];
        }
      }
    }

    setState(() {});
    _notify();

    // Focus next empty or last filled
    final nextEmpty = _controllers
        .take(_wordCount)
        .toList()
        .indexWhere((c) => c.text.isEmpty);
    if (nextEmpty != -1 && nextEmpty < _wordCount) {
      _focusNodes[nextEmpty].requestFocus();
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    _distributeWords(text, startIndex: 0);
  }

  void clearAll() {
    for (var i = 0; i < 24; i++) {
      _controllers[i].clear();
    }
    setState(() {});
    _notify();
  }

  String get currentPhrase {
    final words = <String>[];
    for (var i = 0; i < _wordCount; i++) {
      final w = _controllers[i].text.trim().toLowerCase();
      if (w.isNotEmpty) words.add(w);
    }
    return words.join(' ');
  }

  int get filledWordCount {
    var count = 0;
    for (var i = 0; i < _wordCount; i++) {
      if (_controllers[i].text.trim().isNotEmpty) count++;
    }
    return count;
  }

  bool get isComplete => filledWordCount == _wordCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Controls row: 12 vs 24 words, Paste, Clear, Show/Hide
        Row(
          children: [
            // 12 Words chip
            FilterChip(
              label: const Text('12 Words', style: TextStyle(fontSize: 12)),
              selected: _wordCount == 12,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => _setWordCount(12),
            ),
            const SizedBox(width: 8),
            // 24 Words chip
            FilterChip(
              label: const Text('24 Words', style: TextStyle(fontSize: 12)),
              selected: _wordCount == 24,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => _setWordCount(24),
            ),
            const Spacer(),
            // Paste Button
            IconButton(
              tooltip: 'Paste phrase from clipboard',
              icon: const Icon(Icons.content_paste_rounded, size: 20),
              visualDensity: VisualDensity.compact,
              onPressed: pasteFromClipboard,
            ),
            // Visibility toggle
            IconButton(
              tooltip: _obscure ? 'Show words' : 'Hide words',
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
            // Clear Button
            if (filledWordCount > 0)
              IconButton(
                tooltip: 'Clear all boxes',
                icon: const Icon(Icons.backspace_outlined, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: clearAll,
              ),
          ],
        ),
        const SizedBox(height: 6),

        // Helper label with progress indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Enter recovery phrase from any wallet:',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$filledWordCount / $_wordCount words',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isComplete ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Grid of word boxes (2 columns)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _wordCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.2,
          ),
          itemBuilder: (context, index) {
            final hasFocus = _focusNodes[index].hasFocus;
            final isFilled = _controllers[index].text.trim().isNotEmpty;

            return Container(
              decoration: BoxDecoration(
                color: hasFocus
                    ? scheme.primary.withValues(alpha: 0.08)
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hasFocus
                      ? scheme.primary
                      : (isFilled
                            ? scheme.outlineVariant
                            : scheme.outlineVariant.withValues(alpha: 0.4)),
                  width: hasFocus ? 1.5 : 1.0,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              child: Row(
                children: [
                  Text(
                    '${index + 1}.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: hasFocus
                          ? scheme.primary
                          : scheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      textInputAction: index == _wordCount - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'word ${index + 1}',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant.withValues(
                            alpha: 0.35,
                          ),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) => _onWordChanged(index, val),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
