import 'package:flutter_test/flutter_test.dart';
import 'package:gavel/data/links.dart';

void main() {
  test('People and New debate links open their tabs', () {
    expect(tabFor(Uri.parse('thegavel://people')), 2);
    expect(tabFor(Uri.parse('thegavel://new')), 3);
  });

  test('anything else opens nothing', () {
    expect(tabFor(Uri.parse('thegavel://elsewhere')), isNull);
    expect(tabFor(Uri.parse('thearenadtd://people')), isNull);
    expect(tabFor(null), isNull);
  });
}
