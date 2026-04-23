import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/auth_provider.dart';
import '../models/user_profile.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../screens/admin_dashboard_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _displayNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String _paymentMethod = '';
  String? _photoUrl;
  bool _isUploading = false;

  final List<String> _paymentOptions = [
    'Credit Card (Visa/Mastercard)',
    'FPS',
    'AlipayHK',
    'WeChat Pay HK',
    'PayMe',
    'Octopus App',
    'Apple Pay',
    'Google Pay',
    'Tap & Go',
    'Bank Transfer',
    'Cash on Delivery'
  ];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final appUser = auth.appUser;
    if (appUser != null) {
      _displayNameCtrl.text = appUser.displayName;
      _addressCtrl.text = appUser.shippingAddress;
      _paymentMethod = appUser.paymentMethod;
      _photoUrl = appUser.photoUrl;
    }
  }

  Future<void> _pickAndUploadAvatar() async {
  setState(() => _isUploading = true);

  try {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) throw Exception('未登录');

    Uint8List? imageBytes;
    String extension = 'jpg';

    if (kIsWeb) {
      // Web 平台：使用 file_picker
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) {
        throw Exception('未选择文件');
      }
      imageBytes = result.files.first.bytes;
      extension = result.files.first.extension ?? 'jpg';
    } else {
      // Mobile 平台：使用 image_picker
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 70,
      );
      if (pickedFile == null) return;
      imageBytes = await pickedFile.readAsBytes();
      extension = pickedFile.name.split('.').lastOrNull ?? 'jpg';
    }

    if (imageBytes == null || imageBytes.isEmpty) {
      throw Exception('图片数据为空');
    }

    final ref = FirebaseStorage.instance.ref().child('avatars/${user.uid}.$extension');
    final uploadTask = ref.putData(imageBytes);
    final snapshot = await uploadTask.whenComplete(() {});

    if (snapshot.state != TaskState.success) {
      throw Exception('上传失败：${snapshot.state}');
    }

    final url = await ref.getDownloadURL();

    // 更新 Firestore
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'photoUrl': url,
    });

    // 更新本地模型
    auth.appUser!.photoUrl = url;
    setState(() {
      _photoUrl = url;
      _isUploading = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('pfp update successfully!')),
    );
  } catch (e) {
    print('头像上传失败: $e');
    setState(() => _isUploading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('上传失败：$e'), backgroundColor: Colors.red),
    );
  }
}

  Future<void> _saveUserData() async {
    final auth = context.read<AuthProvider>();
    if (auth.user == null) return;

    await auth.updateUserData(
      displayName: _displayNameCtrl.text.trim(),
      shippingAddress: _addressCtrl.text.trim(),
      paymentMethod: _paymentMethod,
    );
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('updated')));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final firebaseUser = auth.user;
    final appUser = auth.appUser;

    if (firebaseUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('请先登录查看个人资料'),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: () => context.go('/login'), child: const Text('前往登录')),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 【头像上传与显示】
            GestureDetector(
              onTap: _isUploading ? null : _pickAndUploadAvatar,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.grey[800],
                    backgroundImage: _photoUrl != null ? NetworkImage(_photoUrl!) : null,
                    child: _photoUrl == null ? const Icon(Icons.person, size: 60) : null,
                  ),
                  if (_isUploading)
                    const Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    const Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.blue,
                        child: Icon(Icons.camera_alt, size: 16, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text('Click to change pfp', style: TextStyle(color: Colors.grey, fontSize: 12)),

            const SizedBox(height: 24),

            // UID & Email
            Text('UID: ${firebaseUser.uid}', style: const TextStyle(fontSize: 14, color: Colors.grey)),
            Text('Email: ${firebaseUser.email ?? '未设置'}', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),

            // 显示名称（可编辑）
            TextFormField(
              controller: _displayNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // // 角色与完成交易数
            // if (appUser != null) ...[
            //   Text('role: ${appUser.role == 'trusted' ? 'trusted' : appUser.role == 'suspicious' ? 'suspicious' : 'normal'}'),
            //   Text('Completed trade: ${appUser.completedTransactions} '),
            //   const SizedBox(height: 24),
            // ],

            // 收货地址
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'address',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // 付款方式
            DropdownButtonFormField<String>(
              value: _paymentMethod.isEmpty ? null : _paymentMethod,
              decoration: const InputDecoration(
                labelText: 'Payment method',
                border: OutlineInputBorder(),
              ),
              hint: const Text('choose payment method'),
              items: _paymentOptions.map((option) {
                return DropdownMenuItem<String>(value: option, child: Text(option));
              }).toList(),
              onChanged: (value) => setState(() => _paymentMethod = value ?? ''),
            ),
            const SizedBox(height: 32),

            // 【新增】我的拍卖 / 我的收藏 / 我的聊天 / 我的退款
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.gavel),
                    label: const Text('My Auctions'),
                    onPressed: () => context.go('/my-auctions'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.favorite),
                    label: const Text('My Favorite'),
                    onPressed: () => context.go('/favorites'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.chat),
                    label: const Text('My Chats'),
                    onPressed: () => context.go('/my-chats'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.warning_amber),
                    label: const Text('My refunds'),
                    onPressed: () => context.go('/my-refunds'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),


            ListTile(
              leading: const Icon(Icons.shopping_cart),
              title: const Text('My Sales Management'),
              onTap: () => context.go('/my-sales'),
            ),

            
            
            if (auth.appUser != null)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const Icon(Icons.account_balance_wallet, color: Colors.green, size: 32),
                  title: const Text('My wallet', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${auth.appUser!.walletBalance.toStringAsFixed(2)} HKD',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios),
                  onTap: () {
                    context.go('/wallet');   // 跳轉到交易記錄詳細頁
                  },
                ),
              ),

            const SizedBox(height: 32),

                        // 储存变更
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveUserData,
                child: const Text('Save'),
              ),
            ),
            const SizedBox(height: 12),

            // 【新增】管理員入口按鈕（只有管理員才會顯示）
            if (auth.appUser?.role == 'admin')
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.admin_panel_settings, color: Colors.white),
                  label: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[700],
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AdminDashboardScreen(),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 16),

            // 登出按鈕
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Confirm Logout'),
                      content: const Text('Are you sure you want to log out?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Confirm', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true && context.mounted) {
                    await auth.signOut();           // 先執行登出
                    if (context.mounted) {
                      context.go('/login');         // 使用 go() 清除堆疊，直接跳到登入頁
                    }
                  }
                },
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  
}