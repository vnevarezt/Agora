// A clash knows its meeting only by key, and the warning has to say which
// night it is the way the sheet does.

import 'package:agora/domain/rota_labels.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final es = AppLocale.es.buildSync();

  test('a key reads as the day the rota prints', () {
    expect(meetingKeyLabel(es, '2026-08-07|midweek'), 'VIE 7');
    expect(meetingKeyLabel(es, '2026-08-09|weekend'), 'DOM 9');
  });

  test('a key with no readable date is shown as it is', () {
    expect(meetingKeyLabel(es, 'not-a-date|midweek'), 'not-a-date|midweek');
  });
}
