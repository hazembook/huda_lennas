import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/palette.dart';
import '../../../models/episode_data.dart';

class WordSpanRange {
  const WordSpanRange({
    required this.wordIndex,
    required this.start,
    required this.end,
  });

  final int wordIndex;
  final int start;
  final int end;
}

class ParagraphView extends StatefulWidget {
  const ParagraphView({
    super.key,
    required this.words,
    required this.paragraph,
    required this.ranges,
    required this.textKey,
    required this.currentWordListenable,
    required this.fontSize,
    required this.onWordTap,
  });

  final List<WordTiming> words;
  final ParagraphRange paragraph;
  final List<WordSpanRange> ranges;
  final GlobalKey textKey;
  final ValueNotifier<int> currentWordListenable;
  final double fontSize;
  final ValueChanged<double> onWordTap;

  @override
  State<ParagraphView> createState() => _ParagraphViewState();
}

class _ParagraphViewState extends State<ParagraphView> {
  late int _activeWord;

  bool _contains(int index) =>
      index >= widget.paragraph.start && index < widget.paragraph.end;

  @override
  void initState() {
    super.initState();
    final current = widget.currentWordListenable.value;
    _activeWord = _contains(current) ? current : -1;
    widget.currentWordListenable.addListener(_onWordChanged);
  }

  @override
  void didUpdateWidget(covariant ParagraphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentWordListenable != widget.currentWordListenable) {
      oldWidget.currentWordListenable.removeListener(_onWordChanged);
      widget.currentWordListenable.addListener(_onWordChanged);
    }
    final current = widget.currentWordListenable.value;
    _activeWord = _contains(current) ? current : -1;
  }

  @override
  void dispose() {
    widget.currentWordListenable.removeListener(_onWordChanged);
    super.dispose();
  }

  void _onWordChanged() {
    final next = widget.currentWordListenable.value;
    final nextLocal = _contains(next) ? next : -1;
    if (nextLocal != _activeWord) {
      setState(() => _activeWord = nextLocal);
    }
  }

  void _handleTap(TapUpDetails details) {
    final render = widget.textKey.currentContext?.findRenderObject();
    if (render is! RenderParagraph) return;
    final offset = render.getPositionForOffset(details.localPosition).offset;

    for (final range in widget.ranges) {
      if (offset >= range.start && offset <= range.end) {
        final word = widget.words[range.wordIndex];
        if (word.alignable) widget.onWordTap(word.start);
        return;
      }
    }
    for (final range in widget.ranges) {
      if (offset == range.end + 1) {
        final word = widget.words[range.wordIndex];
        if (word.alignable) widget.onWordTap(word.start);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    for (var i = 0; i < widget.ranges.length; i++) {
      final range = widget.ranges[i];
      final word = widget.words[range.wordIndex];
      final display = word.text == '*' ? '۝' : word.text;
      final active = range.wordIndex == _activeWord;

      TextStyle? style;
      if (word.text == '*') {
        style = TextStyle(
          fontSize: widget.fontSize - 1,
          color: const Color(0xFFB08A55),
        );
      } else if (!word.alignable || active) {
        style = TextStyle(
          color: word.alignable ? ink : const Color(0xFF8A6A3F),
          backgroundColor: active ? highlight : null,
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
        );
      }

      spans.add(TextSpan(text: display, style: style));
      if (i < widget.ranges.length - 1) {
        spans.add(const TextSpan(text: ' '));
      }
    }

    final textWidget = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: _handleTap,
      child: Text.rich(
        TextSpan(
          style: TextStyle(fontSize: widget.fontSize, height: 1.75, color: ink),
          children: spans,
        ),
        key: widget.textKey,
        textDirection: TextDirection.rtl,
      ),
    );

    if (widget.paragraph.type == 'li') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 8),
              child: Text(
                '•',
                style: TextStyle(fontSize: widget.fontSize - 1, color: accent),
              ),
            ),
            Expanded(child: textWidget),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: textWidget,
    );
  }
}
