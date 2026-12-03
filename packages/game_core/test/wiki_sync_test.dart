import 'dart:io';

import 'package:test/test.dart';

import '../tool/wiki_sync.dart';

void main() {
  test('the rules wiki is in step with the engine', () {
    final root = Directory.current.parent.parent.path;
    expect(
      wikiProblems(root),
      isEmpty,
      reason: 'Update the affected pages in wiki/ (German and English), then '
          'run `npm run reviewed` there. See README "Rules wiki".',
    );
  });
}
