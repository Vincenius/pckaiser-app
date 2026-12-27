import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/theme/pk_theme.dart';

/// Text fields stay readable on both surfaces (user report 2026-12-06: a
/// newborn's name sat in a wood-filled field on parchment, ink on oak).
/// Measures what renders: the field's text, label, hint and counter
/// against the field's fill, or the surface behind an unfilled field.
void main() {
  double luminance(Color c) => c.computeLuminance();
  double contrast(Color a, Color b) {
    final la = luminance(a), lb = luminance(b);
    final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  Color colorOf(WidgetTester tester, String text) {
    final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    return p.text.style!.color!;
  }

  final themes = <String, (ThemeData, Color)>{
    'wood': (pkTheme(), PkColors.standard.eiche),
    'parchment': (pkParchmentTheme(pkTheme()), PkColors.standard.pergament),
  };

  for (final MapEntry(key: name, value: (theme, surface)) in themes.entries) {
    testWidgets('text fields on $name are readable', (tester) async {
      final controller = TextEditingController(text: 'Ludwig');
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Material(
            color: surface,
            child: Column(
              children: [
                TextField(
                  controller: controller,
                  maxLength: 20,
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
                const TextField(decoration: InputDecoration(hintText: 'Hint')),
              ],
            ),
          ),
        ),
      );
      final deco = theme.inputDecorationTheme;
      final behind = deco.filled ? deco.fillColor! : surface;

      final typed = tester.widget<EditableText>(
        find.byType(EditableText).first,
      );
      expect(contrast(typed.style.color!, behind), greaterThan(7));
      expect(contrast(colorOf(tester, 'Label'), behind), greaterThan(4.5));
      expect(contrast(colorOf(tester, 'Hint'), behind), greaterThan(4.5));
      expect(contrast(colorOf(tester, '6/20'), surface), greaterThan(4.5));
      expect(contrast(typed.cursorColor, behind), greaterThan(4.5));
    });
  }
}
