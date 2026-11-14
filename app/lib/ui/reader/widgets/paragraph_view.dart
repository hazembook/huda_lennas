import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/palette.dart';
import '../../../models/annotation.dart';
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
    required this.lineHeight,
    required this.annotations,
    this.selectionStart,
    this.selectionEnd,
    required this.onWordTap,
    required this.onWordLongPress,
  });

  final List<WordTiming> words;
  final ParagraphRange paragraph;
  final List<WordSpanRange> ranges;
  final GlobalKey textKey;
  final ValueNotifier<int> currentWordListenable;
  final double fontSize;
  final double lineHeight;
  final List<TextAnnotation> annotations;
  final int? selectionStart;
  final int? selectionEnd;
  final ValueChanged<int> onWordTap;
  final ValueChanged<int> onWordLongPress;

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

  int? _wordIndexAt(Offset localPosition) {
    final render = widget.textKey.currentContext?.findRenderObject();
    if (render is! RenderParagraph) return null;
    final offset = render.getPositionForOffset(localPosition).offset;

    for (final range in widget.ranges) {
      if (offset >= range.start && offset <= range.end) {
        return range.wordIndex;
      }
    }
    for (final range in widget.ranges) {
      if (offset == range.end + 1) {
        return range.wordIndex;
      }
    }
    return null;
  }

  TextAnnotation? _annotationAt(int wordIndex) {
    for (final ann in widget.annotations) {
      if (wordIndex >= ann.startWord && wordIndex <= ann.endWord) {
        return ann;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selStart = widget.selectionStart;
    final selEnd = widget.selectionEnd;

    final spans = <InlineSpan>[];
    for (var i = 0; i < widget.ranges.length; i++) {
      final range = widget.ranges[i];
      final word = widget.words[range.wordIndex];
      final display = word.text == '*' ? '۝' : word.text;
      final active = range.wordIndex == _activeWord;
      final selected =
          selStart != null &&
          selEnd != null &&
          range.wordIndex >= selStart &&
          range.wordIndex <= selEnd;
      final ann = _annotationAt(range.wordIndex);

      final Color? bg;
      if (active) {
        bg = highlight;
      } else if (selected) {
        bg = selectionFill;
      } else if (ann != null) {
        bg = noteHighlightColors[ann.colorIndex % noteHighlightColors.length];
      } else {
        bg = null;
      }

      TextStyle? style;
      if (word.text == '*') {
        style = TextStyle(
          fontSize: widget.fontSize - 1,
          color: const Color(0xFFB08A55),
          backgroundColor: bg,
        );
      } else if (!word.alignable || bg != null || (ann?.hasNote ?? false)) {
        style = TextStyle(
          color: word.alignable ? ink : const Color(0xFF8A6A3F),
          backgroundColor: bg,
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
          decoration: (ann?.hasNote ?? false)
              ? TextDecoration.underline
              : TextDecoration.none,
          decorationColor: const Color(0x996B4220),
          decorationThickness: 1.3,
        );
      }

      spans.add(TextSpan(text: display, style: style));
      if (i < widget.ranges.length - 1) {
        final nextIdx = range.wordIndex + 1;
        final nextSelected =
            selStart != null &&
            selEnd != null &&
            nextIdx >= selStart &&
            nextIdx <= selEnd;
        final nextAnn = _annotationAt(nextIdx);
        final sameAnn = ann != null && nextAnn?.id == ann.id;
        final Color? spaceBg = (selected && nextSelected)
            ? selectionFill
            : sameAnn
            ? noteHighlightColors[ann.colorIndex % noteHighlightColors.length]
            : null;
        final underlineSpace = sameAnn && ann.hasNote;

        spans.add(
          TextSpan(
            text: ' ',
            style: (spaceBg == null && !underlineSpace)
                ? null
                : TextStyle(
                    backgroundColor: spaceBg,
                    decoration: underlineSpace
                        ? TextDecoration.underline
                        : TextDecoration.none,
                    decorationColor: const Color(0x996B4220),
                    decorationThickness: 1.3,
                  ),
          ),
        );
      }
    }

    final textWidget = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final wordIndex = _wordIndexAt(details.localPosition);
        if (wordIndex != null) widget.onWordTap(wordIndex);
      },
      onLongPressStart: (details) {
        final wordIndex = _wordIndexAt(details.localPosition);
        if (wordIndex != null) widget.onWordLongPress(wordIndex);
      },
      child: Text.rich(
        TextSpan(
          style: TextStyle(
            fontSize: widget.fontSize,
            height: widget.lineHeight,
            color: ink,
          ),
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
