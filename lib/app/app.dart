import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import 'router.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StockControl',
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}