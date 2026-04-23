import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dark_market/main.dart';

void main() {
  testWidgets('Dark Market launches successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const DarkMarketApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}