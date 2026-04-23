import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';

// Screens
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/auction_list_screen.dart';
import 'screens/auction_edit_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/my_auctions_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/auction_detail_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/chat_list_screen.dart';
import 'screens/my_refunds_screen.dart';
import 'screens/my_sales_screen.dart';
import 'screens/wallet_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/admin_refund_review_screen.dart';
import 'screens/admin_account_management_screen.dart';
import 'screens/admin_auctions_screen.dart';
import 'screens/admin_analytics_screen.dart';
import 'screens/admin_register_screen.dart';

// Models
import '../models/auction_item.dart';

GoRouter buildRouter(BuildContext context) {
  return GoRouter(
    initialLocation: '/list',
    debugLogDiagnostics: true,

    redirect: (ctx, state) {
      final auth = ctx.read<AuthProvider>();
      final path = state.uri.path;

      if (!auth.isLoggedIn) {
        return (path == '/login' || path == '/register') ? null : '/login';
      }

      if (path == '/login' || path == '/register') {
        return '/list';
      }

      // Admin 頁面保護 - 加強判斷
      if (path.startsWith('/admin')) {
        if (auth.appUser?.role != 'admin') {
          return '/list';
        }
      }

      return null;
    },

            routes: [
      // 認證頁面
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),

      // ==================== 管理員路由（還原） ====================
      GoRoute(
        path: '/admin/register',
        builder: (context, state) => const AdminRegisterScreen(),
      ),

      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),

      GoRoute(
        path: '/admin/refund-review',
        builder: (context, state) => const AdminRefundReviewScreen(),
      ),

      GoRoute(
        path: '/admin/accounts',
        builder: (context, state) => const AdminAccountManagementScreen(),
      ),

      GoRoute(
        path: '/admin/auctions',
        builder: (context, state) => const AdminAuctionsScreen(),
      ),

      GoRoute(
        path: '/admin/analytics',
        builder: (context, state) => const AdminAnalyticsScreen(),
      ),

      // ==================== 一般用戶 ShellRoute ====================
      ShellRoute(
        builder: (context, state, child) {
          return Scaffold(
            body: child,
            bottomNavigationBar: BottomNavigationBar(
              currentIndex: _getSelectedIndex(state.uri.path),
              onTap: (index) {
                if (index == 0) context.go('/list');
                if (index == 1) context.go('/edit');
                if (index == 2) context.go('/profile');
              },
              type: BottomNavigationBarType.fixed,
              selectedItemColor: Theme.of(context).colorScheme.primary,
              unselectedItemColor: Colors.grey,
              showSelectedLabels: true,
              showUnselectedLabels: true,
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
                BottomNavigationBarItem(
                  icon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.add_circle, size: 40),
                  ),
                  label: 'Sell',
                ),
                BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
              ],
            ),
          );
        },
        routes: [
          GoRoute(path: '/list', builder: (_, __) => const AuctionListScreen()),
          GoRoute(
            path: '/edit',
            builder: (context, state) {
              final existingItem = state.extra as AuctionItem?;
              return AuctionEditScreen(existingItem: existingItem);
            },
          ),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(path: '/my-auctions', builder: (_, __) => const MyAuctionsScreen()),
          GoRoute(path: '/favorites', builder: (_, __) => const FavoritesScreen()),
          GoRoute(path: '/detail', builder: (context, state) {
            final id = state.extra as String?;
            return AuctionDetailScreen(auctionId: id ?? '');
          }),
          GoRoute(path: '/chat/:sellerUid', builder: (context, state) {
            final sellerUid = state.pathParameters['sellerUid']!;
            return ChatScreen(sellerUid: sellerUid, auctionId: '');
          }),
          GoRoute(path: '/my-chats', builder: (_, __) => const ChatListScreen()),
          GoRoute(path: '/my-refunds', builder: (_, __) => const MyRefundsScreen()),
          GoRoute(path: '/my-sales', builder: (_, __) => const MySalesManagementScreen()),
          GoRoute(path: '/wallet', builder: (_, __) => const WalletScreen()),
        ],
      ),
    ],
  );
}

int _getSelectedIndex(String path) {
  if (path.startsWith('/list') || path == '/') return 0;
  if (path.startsWith('/edit')) return 1;
  if (path.startsWith('/profile')) return 2;
  return 0;
}