import 'package:flutter/material.dart';
import 'data/stores.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.I.load();
  await History.I.load();
  runApp(const DikjayaApp());
}

class DikjayaApp extends StatelessWidget {
  const DikjayaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DIKJAYA SCANNER PRO',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomePage(),
      );
}
