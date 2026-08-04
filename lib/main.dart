import 'package:flutter/material.dart';

void main() => runApp(const RescueApp());

class RescueApp extends StatelessWidget {
  const RescueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rescue',
      theme: ThemeData(useMaterial3: true),
      home: const Scaffold(body: Center(child: Text('Rescue'))),
    );
  }
}
