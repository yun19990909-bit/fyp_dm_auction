import 'package:flutter/material.dart';
class ErrorRetry extends StatelessWidget {
  final String message; final VoidCallback onRetry;
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(message), const SizedBox(height: 8),
      ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
    ]),
  );
}