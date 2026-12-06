import 'package:flutter_test/flutter_test.dart';
import 'package:stock_control/app/app.dart';

void main() {
  testWidgets('App renders login page', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('StockControl'), findsOneWidget);
  });
}