import 'package:flutter/foundation.dart';
import '../models/auction_item.dart';
import '../services/firestore_service.dart';
import '../providers/auth_provider.dart';

class AuctionProvider extends ChangeNotifier {
  final FirestoreService _firestore;
  List<AuctionItem> auctions = [];
  Set<String> _favoriteIds = {};   // 用 Set 管理收藏 ID

  AuctionProvider(this._firestore) {
    _firestore.watchAuctions().listen((items) {
      auctions = items;
      notifyListeners();
    });
  }

    // 切換收藏（修正版）
  Future<void> toggleFavorite(String auctionId, String userId) async {
    if (userId.isEmpty) return;

    try {
      final isCurrentlyFavorited = _favoriteIds.contains(auctionId);

      if (isCurrentlyFavorited) {
        await _firestore.unfavoriteAuction(userId, auctionId);
        _favoriteIds.remove(auctionId);
        print('取消收藏: $auctionId');
      } else {
        await _firestore.favoriteAuction(userId, auctionId);
        _favoriteIds.add(auctionId);
        print('✅ 成功加入收藏: $auctionId');
      }

      notifyListeners();
    } catch (e) {
      print('收藏操作失敗: $e');
    }
  }

  // 檢查是否已收藏
  bool isFavorited(String auctionId) {
    return _favoriteIds.contains(auctionId);
  }

  Future<void> refreshAuctions() async {
    try {
      auctions = await _firestore.getAllAuctions();
      notifyListeners();
      print('拍賣列表已刷新，共 ${auctions.length} 筆');
    } catch (e) {
      print('刷新失敗: $e');
    }
  }

    // 在 AuctionProvider 類別中加入這個方法
Future<void> loadUserFavorites(String userId) async {
  if (userId.isEmpty) {
    _favoriteIds.clear();
    notifyListeners();
    return;
  }

  try {
    final ids = await _firestore.getFavoriteIds(userId);
    _favoriteIds = Set.from(ids);
    print('✅ 已載入用戶 ${userId.substring(0, 8)}... 的收藏，共 ${ids.length} 筆');
    notifyListeners();
  } catch (e) {
    print('載入用戶收藏失敗: $e');
    _favoriteIds.clear();
    notifyListeners();
  }
}
}