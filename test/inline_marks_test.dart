import 'package:flutter_test/flutter_test.dart';
import 'package:nsl_writer_tools/core/wiki_links.dart';

void main() {
  group('parseInlineMarks', () {
    test('plain text is one run', () {
      expect(parseInlineMarks('สวัสดี'), [const InlineRun('สวัสดี')]);
    });
    test('bold, italic and both', () {
      expect(parseInlineMarks('a **b** c *d* e ***f***'), [
        const InlineRun('a '),
        const InlineRun('b', bold: true),
        const InlineRun(' c '),
        const InlineRun('d', italic: true),
        const InlineRun(' e '),
        const InlineRun('f', bold: true, italic: true),
      ]);
    });
    test('spaces inside the marks, lone stars and line breaks stay text', () {
      expect(parseInlineMarks('2 * 3 * 4'), [const InlineRun('2 * 3 * 4')]);
      expect(parseInlineMarks('** x **'), [const InlineRun('** x **')]);
      expect(parseInlineMarks('*a\nb*'), [const InlineRun('*a\nb*')]);
    });
    test('Thai text between the marks', () {
      expect(parseInlineMarks('เธอคือ **ไลรา วาเลน** กัปตัน'),
          [const InlineRun('เธอคือ '), const InlineRun('ไลรา วาเลน', bold: true), const InlineRun(' กัปตัน')]);
    });
  });

  group('toggleMark', () {
    test('wraps the selection and keeps it selected', () {
      final r = toggleMark('hello world', 6, 11, '**');
      expect((r.text, r.start, r.end), ('hello **world**', 8, 13));
    });
    test('empty selection inserts a pair with the caret between', () {
      final r = toggleMark('ab', 1, 1, '*');
      expect((r.text, r.start, r.end), ('a**b', 2, 2));
    });
    test('toggles off when the marks sit just outside the selection', () {
      final r = toggleMark('hello **world**', 8, 13, '**');
      expect((r.text, r.start, r.end), ('hello world', 6, 11));
    });
    test('toggles off when the selection includes the marks', () {
      final r = toggleMark('hello **world**', 6, 15, '**');
      expect((r.text, r.start, r.end), ('hello world', 6, 11));
    });
    test('italic inside bold adds italic instead of stripping the bold marks', () {
      final r = toggleMark('**world**', 2, 7, '*');
      expect(r.text, '***world***');
      expect(parseInlineMarks(r.text), [const InlineRun('world', bold: true, italic: true)]);
    });
  });
}
