import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'package:go_router/go_router.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
  if (!_form.currentState!.validate()) return;

  setState(() => _busy = true);

  try {
    await context.read<AuthProvider>().register(
          _email.text.trim(),
          _password.text.trim(),
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign up successfully!')),
      );

      // 註冊成功後直接跳轉到 List 頁面
      context.go('/list');
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('註冊失敗：$e')),
      );
    }
  } finally {
    if (mounted) setState(() => _busy = false);
  }
}

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Create account')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Form(key: _form, child: Column(children: [
        TextFormField(controller: _email, decoration: const InputDecoration(labelText: 'Email'),
          validator: (v)=> v!=null && v.contains('@')? null : 'Enter a valid email'),
        TextFormField(controller: _password, decoration: const InputDecoration(labelText: 'Password'), obscureText: true,
          validator: (v)=> (v??'').length>=6? null : 'Min 6 chars'),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy? null : _submit, child: const Text('Register')),
        TextButton(
  onPressed: () => context.go('/login'), 
  child: const Text('Back to sign in'),
),
      ])),
    ),
  );
}