import 'package:flutter_test/flutter_test.dart';

import 'package:iptv_app/main.dart';

void main() {
  test('el nombre de la app es iptv-app', () {
    expect(nombreApp, 'iptv-app');
  });

  testWidgets('la app arranca y muestra el nombre iptv-app', (tester) async {
    await tester.pumpWidget(const AplicacionIptv());

    expect(find.text('iptv-app'), findsOneWidget);
  });
}
