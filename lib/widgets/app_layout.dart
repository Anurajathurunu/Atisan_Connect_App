import 'package:flutter/material.dart';

class AppLayout extends StatelessWidget {
  final Widget body;
  final String title;
  final List<Widget>? actions;

  const AppLayout({
    super.key,
    required this.body,
    required this.title,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(

      backgroundColor: const Color(0xFFFBF9F5),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18),
        ),

        backgroundColor: const Color(0xFF795548),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: actions,
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(5.0, 0.0, 8.4, 8.4),
        child: body,
      ),
    );
  }
}