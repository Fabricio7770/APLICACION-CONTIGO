import 'package:flutter_test/flutter_test.dart';
import 'package:contigo_panel/main.dart';

void main() {
  testWidgets('Sin configuracion muestra el aviso de conexion', (tester) async {
    await tester.pumpWidget(const PanelApp());
    expect(find.textContaining('Falta configurar la conexion'), findsOneWidget);
  });
}
