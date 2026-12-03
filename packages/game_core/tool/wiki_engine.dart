/// Browser entry point of the wiki calculators: runs the REAL rules, so the
/// calculators cannot drift from the game. Compiled by `npm run engine` in
/// `wiki/`; `calculate` is plain Dart so the tests can call it too.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'wiki_calculators.dart';

@JS('pckaiserCalculate')
external set _pckaiserCalculate(JSFunction f);

void main() {
  _pckaiserCalculate = ((String kind, String input) =>
          jsonEncode(calculate(kind, jsonDecode(input) as Map<String, dynamic>)))
      .toJS;
}
