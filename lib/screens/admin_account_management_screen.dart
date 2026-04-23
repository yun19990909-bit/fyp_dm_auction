import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'package:go_router/go_router.dart';

class AdminAccountManagementScreen extends StatefulWidget {
  const AdminAccountManagementScreen({super.key});

  @override
  State<AdminAccountManagementScreen> createState() => _AdminAccountManagementScreenState();
}

class _AdminAccountManagementScreenState extends State<AdminAccountManagementScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Management'),
        backgroundColor: Colors.red[900],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/admin'),
        ),
      ),
      
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', whereIn: ['normal', 'trusted'])
            .orderBy('displayName')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('載入錯誤: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('no account yet'));
          }

          final users = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: users.length,
            itemBuilder: (context, index) {
              final data = users[index].data() as Map<String, dynamic>;
              final uid = users[index].id;
              final role = data['role']?.toString() ?? 'normal';
              final displayName = data['displayName']?.toString() ?? 'no name';
              final email = data['email']?.toString() ?? 'no email';
              final isBanned = data['isBanned'] ?? false;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isBanned ? Colors.red[100] : Colors.grey[300],
                    child: Icon(
                      isBanned ? Icons.block : Icons.person,
                      color: isBanned ? Colors.red : Colors.grey[700],
                    ),
                  ),
                  title: Text(displayName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('UID: $uid'),
                      Text('Email: $email'),
                      Text('角色: ${role == 'trusted' ? 'trusted' : 'normal'}'),
                    ],
                  ),
                  trailing: Switch(
                    value: isBanned,
                    activeColor: Colors.red,
                    onChanged: (value) => _toggleBan(uid, value),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // 封禁 / 解封用戶（增加保護：不能封禁管理員）
  Future<void> _toggleBan(String uid, bool ban) async {
    try {
      // 額外檢查：防止管理員被封禁（雖然列表已過濾，但多一層保護）
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final userRole = userDoc.data()?['role']?.toString() ?? 'normal';

      if (userRole == 'admin') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You cant ban another admin'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'isBanned': ban,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ban ? 'This account is banned' : 'This account is unbanned'),
            backgroundColor: ban ? Colors.red : Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('操作失敗: $e')),
        );
      }
    }
  }
}