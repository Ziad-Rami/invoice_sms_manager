import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/home/home_screen.dart';
import 'theme/app_theme.dart';

/// App entry point.
///
/// Permission requests are intentionally NOT fired here on startup —
/// they're requested contextually the first time the user actually tries
/// to send an invoice (see HomeScreen._onSendPressed). Front-loading a
/// permission prompt before the user understands why it's needed is a
/// common cause of "Deny" taps; asking at the point of use gives much
/// higher grant rates in practice.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: InvoiceSmsApp()));
}

class InvoiceSmsApp extends StatelessWidget {
  const InvoiceSmsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Invoice SMS Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeScreen(),
    );
  }
}
