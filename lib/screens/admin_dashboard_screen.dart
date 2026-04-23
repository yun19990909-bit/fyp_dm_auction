import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';


class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.red[900],
        actions: [
        // 最終版主題切換按鈕 - 徹底隔離 GoRouter refresh
        StatefulBuilder(
          builder: (context, setLocalState) {
            final themeProvider = context.watch<ThemeProvider>();
            return IconButton(
              icon: Icon(
                themeProvider.themeMode == ThemeMode.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: Colors.white,
              ),
              tooltip: 'Toggle Theme',
              onPressed: () {
                // 使用局部 setState + 延遲，避免觸發全局 refresh
                themeProvider.toggleTheme();
                
                // 強制讓事件循環過去，減少 redirect 觸發
                Future.delayed(const Duration(milliseconds: 10), () {
                  if (context.mounted) {
                    setLocalState(() {});
                  }
                });
              },
            );
          },
        ),

        // 登出按鈕
        IconButton(
          icon: const Icon(Icons.logout),
          tooltip: 'Logout',
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Confirm Logout'),
                content: const Text('Are you sure you want to log out?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
                ],
              ),
            );

            if (confirm == true && context.mounted) {
              await auth.signOut();
              if (context.mounted) context.go('/login');
            }
          },
        ),
      ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome back, ${auth.appUser?.displayName ?? 'Admin'}',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('Dark Market Admin Panel', style: TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 32),

            // Real-time Statistics
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').snapshots(),
              builder: (context, userSnapshot) {
                final totalUsers = userSnapshot.data?.docs.length ?? 0;

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('auctions').snapshots(),
                  builder: (context, auctionSnapshot) {
                    final totalAuctions = auctionSnapshot.data?.docs.length ?? 0;

                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('refund_requests')
                          .where('status', isEqualTo: 'pending')
                          .snapshots(),
                      builder: (context, refundSnapshot) {
                        final pendingRefunds = refundSnapshot.data?.docs.length ?? 0;

                        return Row(
                          children: [
                            _buildStatCard('Total Users', totalUsers.toString(), Icons.people, Colors.blue),
                            const SizedBox(width: 12),
                            _buildStatCard('Total Auctions', totalAuctions.toString(), Icons.gavel, Colors.orange),
                            const SizedBox(width: 12),
                            _buildStatCard('Pending Refunds', pendingRefunds.toString(), Icons.request_page, Colors.red),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 32),

            const Text('Management Tools', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                children: [
                  _buildMenuCard(
                    context,
                    icon: Icons.request_page,
                    title: 'Refund Review',
                    color: Colors.red,
                    onTap: () => context.go('/admin/refund-review'),
                  ),
                  _buildMenuCard(
                    context,
                    icon: Icons.people,
                    title: 'Account Management',
                    color: Colors.blue,
                    onTap: () => context.go('/admin/accounts'),
                  ),
                  _buildMenuCard(
                    context,
                    icon: Icons.gavel,
                    title: 'Auction Management',
                    color: Colors.orange,
                    onTap: () => context.go('/admin/auctions'),
                  ),
                  _buildMenuCard(
                    context,
                    icon: Icons.analytics,
                    title: 'Analytics',
                    color: Colors.purple,
                    onTap: () => context.go('/admin/analytics'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, size: 32, color: color),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}