import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/widgets/full_news_pane.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('compact Full layout keeps news accessible beside connection UI',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: SizedBox(
          width: 600,
          height: 450,
          child: FullNewsPane(
            lang: 'fa',
            child: Text('Connection controls'),
          ),
        ),
      ),
    ));

    expect(find.text('اخبار شرکت'), findsOneWidget);
    expect(
        find.byWidgetPredicate(
            (widget) => widget is TextButton && widget.onPressed != null),
        findsOneWidget);
    expect(find.text('Connection controls'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
