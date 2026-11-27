import 'package:flutter_hbb/desktop/lite/lite_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('company page URL must be HTTPS', () {
    expect(parseLiteNewsUrl('https://example.com/news'), isNotNull);
    expect(parseLiteNewsUrl('http://example.com/news'), isNull);
    expect(parseLiteNewsUrl('file:///C:/news.html'), isNull);
    expect(parseLiteNewsUrl(''), isNull);
  });
}
