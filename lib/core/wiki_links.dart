/// Parsing helpers for `[[title]]` links used in entry bodies.
final _linkRe = RegExp(r'\[\[([^\[\]]+)\]\]');

class BodySegment {
  const BodySegment(this.text, {this.isLink = false});

  /// Plain text, or the link target when [isLink] is true.
  final String text;
  final bool isLink;
}

/// Splits [body] into plain-text and link segments, preserving order.
List<BodySegment> parseBody(String body) {
  final out = <BodySegment>[];
  var last = 0;
  for (final m in _linkRe.allMatches(body)) {
    if (m.start > last) out.add(BodySegment(body.substring(last, m.start)));
    out.add(BodySegment(m.group(1)!.trim(), isLink: true));
    last = m.end;
  }
  if (last < body.length) out.add(BodySegment(body.substring(last)));
  return out;
}

/// Unique link targets referenced in [body], in first-seen order.
List<String> extractLinks(String body) {
  final seen = <String>{};
  for (final m in _linkRe.allMatches(body)) {
    seen.add(m.group(1)!.trim());
  }
  return seen.toList();
}

/// Replaces `[[x]]` with `x`.
String stripLinks(String body) =>
    body.replaceAllMapped(_linkRe, (m) => m.group(1)!.trim());

/// Rewrites every `[[from]]` in [body] to `[[to]]`.
String renameLinkTarget(String body, String from, String to) =>
    body.replaceAllMapped(_linkRe, (m) => m.group(1)!.trim() == from ? '[[$to]]' : m.group(0)!);

/// A short excerpt of [body] around the first link to [target], links stripped.
String? backlinkSnippet(String body, String target, {int before = 40, int after = 50}) {
  final plain = stripLinks(body);
  final at = plain.indexOf(target);
  if (at < 0) return null;
  final start = (at - before).clamp(0, plain.length);
  final end = (at + target.length + after).clamp(0, plain.length);
  return '${start > 0 ? '…' : ''}${plain.substring(start, end)}${end < plain.length ? '…' : ''}';
}

/// If the caret sits inside an unclosed `[[`, returns the query typed so far
/// and where the `[[` begins (for autocomplete). Otherwise null.
({String query, int start})? activeLinkQuery(String text, int caret) {
  if (caret < 2 || caret > text.length) return null;
  final before = text.substring(0, caret);
  final open = before.lastIndexOf('[[');
  if (open < 0) return null;
  final tail = before.substring(open + 2);
  if (tail.contains(']') || tail.contains('\n')) return null;
  return (query: tail, start: open);
}

/// A run of plain text with inline emphasis, from `**bold**` and `*italic*` (also `***both***`).
class InlineRun {
  const InlineRun(this.text, {this.bold = false, this.italic = false});
  final String text;
  final bool bold, italic;

  @override
  bool operator ==(Object other) => other is InlineRun && other.text == text && other.bold == bold && other.italic == italic;
  @override
  int get hashCode => Object.hash(text, bold, italic);
  @override
  String toString() => 'InlineRun($text${bold ? ', bold' : ''}${italic ? ', italic' : ''})';
}

// ***x*** | **x** | *x* — no line breaks inside, and no space right inside the marks, so "2 * 3 * 4" stays text.
final _markRe = RegExp(r'\*\*\*([^\s*](?:[^*\n]*?[^\s*])?)\*\*\*|\*\*([^\s*](?:[^*\n]*?[^\s*])?)\*\*|\*([^\s*](?:[^*\n]*?[^\s*])?)\*');

/// Splits [text] (one plain segment of a body, links already taken out) into emphasis runs.
List<InlineRun> parseInlineMarks(String text) {
  final out = <InlineRun>[];
  var last = 0;
  for (final m in _markRe.allMatches(text)) {
    if (m.start > last) out.add(InlineRun(text.substring(last, m.start)));
    if (m.group(1) != null) {
      out.add(InlineRun(m.group(1)!, bold: true, italic: true));
    } else if (m.group(2) != null) {
      out.add(InlineRun(m.group(2)!, bold: true));
    } else {
      out.add(InlineRun(m.group(3)!, italic: true));
    }
    last = m.end;
  }
  if (last < text.length) out.add(InlineRun(text.substring(last)));
  return out;
}

/// Wraps the selection [start]..[end] of [text] in [mark] (`**` or `*`), or inserts an empty pair at the caret.
/// If the selection is already wrapped in exactly that mark, the mark is removed instead.
/// Returns the new text and selection.
({String text, int start, int end}) toggleMark(String text, int start, int end, String mark) {
  final s = start.clamp(0, text.length), e = end.clamp(s, text.length);
  final m = mark.length;
  // Already wrapped just outside the selection.
  if (s >= m && e + m <= text.length && text.substring(s - m, s) == mark && text.substring(e, e + m) == mark) {
    // "**x**" must not be read as italic-wrapped when toggling italic with the bold marks around it.
    final boldAround = m == 1 && s >= 2 && e + 2 <= text.length && text.substring(s - 2, s) == '**' && text.substring(e, e + 2) == '**';
    if (!boldAround) {
      return (text: text.replaceRange(e, e + m, '').replaceRange(s - m, s, ''), start: s - m, end: e - m);
    }
  }
  // Selection includes the marks.
  if (e - s >= 2 * m && text.substring(s, s + m) == mark && text.substring(e - m, e) == mark && !(m == 1 && e - s >= 4 && text.substring(s, s + 2) == '**')) {
    return (text: text.substring(0, s) + text.substring(s + m, e - m) + text.substring(e), start: s, end: e - 2 * m);
  }
  final picked = text.substring(s, e);
  return (text: text.replaceRange(s, e, '$mark$picked$mark'), start: s + m, end: s + m + picked.length);
}
