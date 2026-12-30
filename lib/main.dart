import 'package:material_ui/material_ui.dart';

const String nombreApp = 'iptv-app';

void main() {
  runApp(const AplicacionIptv());
}

class AplicacionIptv extends StatelessWidget {
  const AplicacionIptv({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: nombreApp,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.blue),
      ),
      home: const Scaffold(
        body: Center(child: Text(nombreApp)),
      ),
    );
  }
}
