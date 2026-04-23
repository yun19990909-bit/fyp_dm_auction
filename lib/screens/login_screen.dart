import 'package:dark_market/screens/admin_register_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../providers/auction_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isAdminMode = false;   // 切換管理員模式
  bool _isLoading = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final auth = context.read<AuthProvider>();
      await auth.signIn(_emailCtrl.text.trim(), _passwordCtrl.text.trim());

      // 強制重新載入用戶資料，確保 role 最新
      await auth.refreshUserData();

      final appUser = auth.appUser;

      print('=== 登入後檢查 ===');
      print('Role: ${appUser?.role}');
      print('isAdmin: ${appUser?.isAdmin}');

      if (_isAdminMode) {
        if (appUser?.isAdmin == true) {
          print('✅ 確認為管理員，跳轉到 /admin');
          if (mounted) context.go('/admin');
        } else {
          await auth.signOut();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('This account doesnt have admin permission'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } else {
        // ==================== 普通用戶登入 ====================
      if (mounted) {
        // 【關鍵修改】：登入成功後，立即載入該用戶的收藏狀態
        final auctionProvider = context.read<AuctionProvider>();
        if (auth.user != null) {
          await auctionProvider.loadUserFavorites(auth.user!.uid);
          print('✅ 已為用戶 ${auth.user!.uid.substring(0, 8)}... 載入收藏狀態');
        }

        // 跳轉到列表頁
        context.go('/list');
      }
    }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('登入失敗: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdminMode ? 'Admin login' : 'Dark Market login'),
        backgroundColor: _isAdminMode ? Colors.red[900] : null,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _form,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 模式切換
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Customer'),
                    icon: Icon(Icons.person),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Admin'),
                    icon: Icon(Icons.admin_panel_settings),
                  ),
                ],
                selected: {_isAdminMode},
                onSelectionChanged: (Set<bool> newSelection) {
                  setState(() => _isAdminMode = newSelection.first);
                },
              ),

              const SizedBox(height: 40),

              TextFormField(
                controller: _emailCtrl,
                decoration: InputDecoration(
                  labelText: _isAdminMode ? 'Admin email' : 'Email',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.email),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v != null && v.contains('@') ? null : 'Please enter valid email',
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _passwordCtrl,
                decoration: InputDecoration(
                  labelText: _isAdminMode ? 'Admin password' : 'Password',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.lock),
                ),
                obscureText: true,
                validator: (v) => (v?.length ?? 0) >= 6 ? null : 'at least 6 letters',
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isAdminMode ? Colors.red[900] : null,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(_isAdminMode ? 'Log in as admin' : 'Log in'),
                ),
              ),

              const SizedBox(height: 16),

              TextButton(
                onPressed: () {
                  print('註冊按鈕被點擊了！isAdminMode = $_isAdminMode');

                  if (_isAdminMode) {
                    print('使用 Navigator 跳轉到 AdminRegisterScreen');
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const AdminRegisterScreen(),
                      ),
                    );
                  } else {
                    context.go('/register');
                  }
                },
                child: Text(
                  _isAdminMode ? 'Sign up new admin account' : 'Sign up an account',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}