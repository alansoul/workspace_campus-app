// ============================================================================
// atlas_markdown_view.dart
// Purpose: Renders Markdown AI responses (headings, fenced code blocks, GFM
//   tables, blockquotes, bullet/numbered lists, and inline formatting) using
//   pure Flutter widgets without third-party Markdown dependencies.
// Role in app: Used inside Copilot chat message bubbles to display structured,
//   selectable Atlas/Mochi answers with one-tap code copying.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Clean, dependency-free Markdown, GFM Table, and Fenced Code renderer for Atlas AI answers.
class AtlasMarkdownView extends StatelessWidget {
  /// Creates a Markdown view styled with `textMain`, `textMuted`, `border`, and `isDark`.
  const AtlasMarkdownView({
    super.key,
    required this.content,
    required this.textMain,
    required this.textMuted,
    required this.border,
    required this.isDark,
  });

  /// Raw Markdown string returned by the Copilot backend.
  final String content;

  /// Primary text color used for headings, body text, and table headers.
  final Color textMain;

  /// Secondary muted color passed by callers for theme consistency.
  final Color textMuted;

  /// Border color applied around rendered GFM tables and row dividers.
  final Color border;

  /// Whether the surrounding surface uses a dark theme (adjusts code/table contrast).
  final bool isDark;

  /// Parses `content` into block elements and renders them in a vertical column.
  @override
  Widget build(BuildContext context) {
    // Parse raw Markdown text into structured blocks before building widgets.
    final blocks = _parseBlocks(content);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          _buildBlock(context, blocks[i]),
          // Add consistent vertical spacing between consecutive blocks.
          if (i < blocks.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }

  /// Builds the Flutter widget corresponding to a single parsed `_MdBlock`.
  Widget _buildBlock(BuildContext context, _MdBlock block) {
    switch (block.type) {
      case _MdBlockType.heading:
        // Scale heading size from H1 (17.0) down to H2 (15.0) and H3 (13.8).
        final fontSize = block.level == 1
            ? 17.0
            : block.level == 2
                ? 15.0
                : 13.8;
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            block.text,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: textMain,
              height: 1.32,
            ),
          ),
        );

      case _MdBlockType.code:
        // Dark-slate fenced code card with language badge, Copy button, and horizontal scroll.
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFF1E293B),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const BoxDecoration(
                  color: Color(0xFF1E293B),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Show detected language tag, defaulting to 'CODE' when omitted.
                    Text(
                      (block.lang.isEmpty ? 'CODE' : block.lang).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    // Copy raw code snippet to the system clipboard and notify the user.
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: block.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Code copied to clipboard'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.copy_rounded, size: 13, color: Color(0xFFCBD5E1)),
                          SizedBox(width: 4),
                          Text(
                            'Copy',
                            style: TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Allow wide code lines to scroll horizontally without wrapping.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  block.text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                    color: Color(0xFFF1F5F9),
                  ),
                ),
              ),
            ],
          ),
        );

      case _MdBlockType.table:
        if (block.rows.isEmpty) return const SizedBox.shrink();
        // First parsed row is treated as the header; remaining rows form the body.
        final headerRow = block.rows.first;
        final bodyRows = block.rows.length > 1 ? block.rows.sublist(1) : <List<String>>[];
        final colCount = headerRow.length;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
            color: isDark
                ? const Color(0xFF0F172A).withValues(alpha: 0.6)
                : const Color(0xFFF8FAFC),
          ),
          // Wrap the table in a horizontal scroll view so narrow screens never overflow.
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder(
                horizontalInside: BorderSide(color: border.withValues(alpha: 0.7)),
              ),
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E293B).withValues(alpha: 0.8)
                        : const Color(0xFFF1F5F9),
                  ),
                  children: [
                    for (var c = 0; c < colCount; c++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Text(
                          headerRow[c],
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                      ),
                  ],
                ),
                for (final row in bodyRows)
                  TableRow(
                    children: [
                      for (var c = 0; c < colCount; c++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: _buildRichLine(c < row.length ? row[c] : '', fontSize: 12),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );

      case _MdBlockType.blockquote:
        // Accent-tinted callout with a purple left bar and italic default styling.
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFA855F7).withValues(alpha: 0.08),
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(12)),
            border: const Border(
              left: BorderSide(color: Color(0xFFA855F7), width: 3),
            ),
          ),
          child: _buildRichLine(block.text, fontSize: 13, italicDefault: true),
        );

      case _MdBlockType.bullet:
        // Circular purple bullet dot aligned to the first line of rich text.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 8),
              child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: Color(0xFFA855F7),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Expanded(child: _buildRichLine(block.text)),
          ],
        );

      case _MdBlockType.numbered:
        // Ordinal prefix stored in `block.level` followed by rich inline text.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '${block.level}.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFA855F7),
                  height: 1.45,
                ),
              ),
            ),
            Expanded(child: _buildRichLine(block.text)),
          ],
        );

      case _MdBlockType.paragraph:
        return _buildRichLine(block.text);
    }
  }

  /// Renders a single line of text with inline `**bold**`, `*italic*`, and `` `code` `` spans.
  Widget _buildRichLine(String line, {double fontSize = 13.5, bool italicDefault = false}) {
    final spans = _parseInlineSpans(
      line,
      TextStyle(
        fontSize: fontSize,
        height: 1.5,
        color: textMain,
        fontStyle: italicDefault ? FontStyle.italic : FontStyle.normal,
      ),
    );
    return SelectableText.rich(TextSpan(children: spans));
  }

  /// Splits `input` into styled `InlineSpan` segments matching bold, italic, or inline code tokens.
  List<InlineSpan> _parseInlineSpans(String input, TextStyle baseStyle) {
    final spans = <InlineSpan>[];
    // Match `**bold**`, `*italic*`, or `` `code` `` tokens in a single left-to-right pass.
    final tokenRegex = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    var lastEnd = 0;

    for (final match in tokenRegex.allMatches(input)) {
      // Preserve any plain text preceding the matched formatting token.
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: input.substring(lastEnd, match.start), style: baseStyle));
      }
      final token = match.group(0) ?? '';
      if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*') && token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`') && token.length > 2) {
        // Pad inline code slightly with spaces and apply a subtle purple pill background.
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              fontSize: (baseStyle.fontSize ?? 13.5) - 1,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFFE9D5FF) : const Color(0xFF6B21A8),
              backgroundColor:
                  isDark ? const Color(0xFF581C87).withValues(alpha: 0.45) : const Color(0xFFF3E8FF),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: baseStyle));
      }
      lastEnd = match.end;
    }

    // Append any trailing plain text after the final token.
    if (lastEnd < input.length) {
      spans.add(TextSpan(text: input.substring(lastEnd), style: baseStyle));
    }
    if (spans.isEmpty) spans.add(TextSpan(text: input, style: baseStyle));
    return spans;
  }

  /// Parses `raw` Markdown text line-by-line into a sequence of `_MdBlock` nodes.
  List<_MdBlock> _parseBlocks(String raw) {
    // Normalize Windows CRLF line endings before scanning line by line.
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final result = <_MdBlock>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      // Skip blank separator lines between blocks.
      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // Fenced Code Block (```lang ... ```)
      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        i++; // Skip closing fence
        result.add(_MdBlock(
          type: _MdBlockType.code,
          text: codeLines.join('\n'),
          lang: lang,
        ));
        continue;
      }

      // GFM Table
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          RegExp(r'^\|?[\s:-]+\|').hasMatch(lines[i + 1].trim())) {
        final rows = <List<String>>[];
        rows.add(_splitTableRow(trimmed));
        i += 2; // Skip separator row
        while (i < lines.length && lines[i].trim().contains('|')) {
          rows.add(_splitTableRow(lines[i].trim()));
          i++;
        }
        result.add(_MdBlock(type: _MdBlockType.table, rows: rows));
        continue;
      }

      // Headings
      final hMatch = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(trimmed);
      if (hMatch != null) {
        result.add(_MdBlock(
          type: _MdBlockType.heading,
          level: hMatch.group(1)!.length,
          text: hMatch.group(2)!.trim(),
        ));
        i++;
        continue;
      }

      // Blockquote
      if (trimmed.startsWith('> ')) {
        result.add(_MdBlock(
          type: _MdBlockType.blockquote,
          text: trimmed.substring(2).trim(),
        ));
        i++;
        continue;
      }

      // Bullet Item
      if (RegExp(r'^[-*•]\s+').hasMatch(trimmed)) {
        result.add(_MdBlock(
          type: _MdBlockType.bullet,
          text: trimmed.replaceFirst(RegExp(r'^[-*•]\s+'), ''),
        ));
        i++;
        continue;
      }

      // Numbered Item
      final numMatch = RegExp(r'^(\d+)\.\s+(.+)$').firstMatch(trimmed);
      if (numMatch != null) {
        result.add(_MdBlock(
          type: _MdBlockType.numbered,
          level: int.tryParse(numMatch.group(1) ?? '1') ?? 1,
          text: numMatch.group(2)!.trim(),
        ));
        i++;
        continue;
      }

      // Paragraph: merge consecutive plain-text lines until a blank line or block marker.
      final para = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final next = lines[i].trim();
        if (next.isEmpty ||
            next.startsWith('#') ||
            next.startsWith('```') ||
            next.startsWith('> ') ||
            RegExp(r'^[-*•]\s+').hasMatch(next) ||
            RegExp(r'^\d+\.\s+').hasMatch(next)) {
          break;
        }
        para.add(next);
        i++;
      }
      result.add(_MdBlock(type: _MdBlockType.paragraph, text: para.join(' ')));
    }

    return result;
  }

  /// Splits a pipe-delimited Markdown table row into trimmed cell strings.
  List<String> _splitTableRow(String line) {
    var clean = line.trim();
    if (clean.startsWith('|')) clean = clean.substring(1);
    if (clean.endsWith('|')) clean = clean.substring(0, clean.length - 1);
    return clean.split('|').map((c) => c.trim()).toList();
  }
}

/// Block-level Markdown element types supported by `AtlasMarkdownView`.
enum _MdBlockType {
  heading,
  code,
  table,
  blockquote,
  bullet,
  numbered,
  paragraph,
}

/// Lightweight data model representing a single parsed Markdown block.
class _MdBlock {
  /// Creates a parsed Markdown block of `type`.
  const _MdBlock({
    required this.type,
    this.text = '',
    this.level = 1,
    this.lang = '',
    this.rows = const [],
  });

  /// Semantic category of this block.
  final _MdBlockType type;

  /// Raw text content (or joined code lines for fenced code blocks).
  final String text;

  /// Heading depth (`1`–`3`) or item number for numbered lists.
  final int level;

  /// Optional language tag from the opening code fence (e.g. `dart`, `sql`).
  final String lang;

  /// Parsed grid of cell strings when `type` is `_MdBlockType.table`.
  final List<List<String>> rows;
}
