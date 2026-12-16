import 'package:flutter/material.dart';

class RoleLoadingScreen extends StatelessWidget {
  const RoleLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}