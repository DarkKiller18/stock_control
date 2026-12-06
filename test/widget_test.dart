import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Simple math test', () {
    expect(1 + 1, 2);
  });

  test('String test', () {
    expect('StockControl'.contains('Stock'), true);
  });

  test('List test', () {
    final list = [1, 2, 3];
    expect(list.length, 3);
  });

  test('Boolean test', () {
    expect(true, true);
  });

  test('Null safety test', () {
    String? name;
    expect(name, isNull);
  });
}