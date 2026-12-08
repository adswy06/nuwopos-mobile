import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api_client.dart';
import 'core/auth_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/shell/main_shell.dart';

void main() {
  final apiClient = ApiClient();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(apiClient),
      child: const NuwoPosApp(),
    ),
  );
}

class NuwoPosApp extends StatelessWidget {
  const NuwoPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return MaterialApp(
      title: 'NuwoPos Mobile',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: auth.brandColor),
      ),
      home: auth.initializing
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : auth.isAuthenticated
              ? const MainShell()
              : const LoginScreen(),
    );
  }
}

