import 'package:flutter/material.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pikafish Analysis',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(child: Text('Pikafish Analysis MVP')),
      ),
    );
  }
}
