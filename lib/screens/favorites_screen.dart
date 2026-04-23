import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auction_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/auction_card.dart';
import '../models/auction_item.dart';
import '../services/firestore_service.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> with AutomaticKeepAliveClientMixin {
  List<AuctionItem> _favorites = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  bool get wantKeepAlive => true;   // 保持狀態，切換 tab 時不重置

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  // 每次頁面顯示時重新載入（解決從其他頁面加入收藏後看不到的問題）
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) {
      setState(() {
        _errorMessage = '請先登入';
        _isLoading = false;
      });
      return;
    }

    // 避免重複載入導致閃爍
    if (_isLoading && _favorites.isNotEmpty) return;

    setState(() => _isLoading = true);

    try {
      final favoriteIds = await FirestoreService().getFavoriteIds(user.uid);
      
      if (favoriteIds.isEmpty) {
        setState(() {
          _favorites = [];
          _errorMessage = null;
          _isLoading = false;
        });
        return;
      }

      final auctions = await FirestoreService().getAuctionsByIds(favoriteIds);
      
      setState(() {
        _favorites = auctions;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (e) {
      print('載入收藏失敗: $e');
      setState(() {
        _errorMessage = '載入收藏失敗，請稍後再試';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);   // 配合 AutomaticKeepAliveClientMixin

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Favorites'),
      ),
      body: _isLoading
    ? const Center(child: CircularProgressIndicator())
    : _errorMessage != null
        ? Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)))
        : _favorites.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.favorite_border, size: 80, color: Colors.grey),
                    SizedBox(height: 16),
                    Text(
                      'You haven\'t favorited any auctions yet',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: _loadFavorites,
                child: GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 280,      // 每張卡片最大寬度（拉寬時不會繼續放大）
                    mainAxisExtent: 255,          // 固定卡片總高度（解決黑色空白關鍵）
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _favorites.length,
                  itemBuilder: (context, i) {
                    return AuctionCard(
                      item: _favorites[i],
                      onTap: () => context.go('/detail', extra: _favorites[i].id),
                    );
                  },
                ),
              ),
    );
  }
}