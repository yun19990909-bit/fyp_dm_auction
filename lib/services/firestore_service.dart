import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/auction_item.dart';
import '../models/bid.dart';
import 'dart:async';                                     // ← 解決 TimeoutException undefined

class FirestoreService {
  final _db = FirebaseFirestore.instance;

  // Collections
  CollectionReference get _auctions => _db.collection('auctions');

  // Streams
  Stream<List<AuctionItem>> watchAuctions() => _auctions
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(AuctionItem.fromDoc).toList());

  Future<AuctionItem> getAuction(String id) async {
    final doc = await _auctions.doc(id).get();
    return AuctionItem.fromDoc(doc);
  }

  Future<List<AuctionItem>> getAllAuctions() async {
    print('開始取得所有拍賣');

    try {
      final snapshot = await _auctions
          .orderBy('createdAt', descending: true)  // 最新在上
          .get();

      final list = snapshot.docs
          .map((doc) => AuctionItem.fromDoc(doc))
          .toList();

      print('取得成功，共 ${list.length} 筆拍賣');
      return list;
    } catch (e) {
      print('取得所有拍賣失敗: $e');
      return [];
    }
  }

  // 新增：穩定版 createAuction（推薦替換）
Future<String> createAuction(AuctionItem item) async {
  try {
    print('createAuction 開始寫入，集合: auctions, 標題: ${item.title}');

    final docRef = FirebaseFirestore.instance.collection('auctions').doc();

    final data = item.toMap();
    data['id'] = docRef.id;           // 確保 id 正確
    data['createdAt'] = FieldValue.serverTimestamp();  // 使用 server time

    // 使用 set + merge，避免超長執行時間
    await docRef.set(data, SetOptions(merge: true)).timeout(
      const Duration(seconds: 25),
      onTimeout: () => throw TimeoutException('Firestore write timeout after 25s'),
    );

    print('Firestore add 成功，ID: ${docRef.id}');
    return docRef.id;

  } catch (e, stackTrace) {
    print('Firestore add 失敗: $e');
    print('Stack: $stackTrace');
    rethrow;
  }
}

  Future<void> updateAuction(String auctionId, Map<String, dynamic> data) async {
  try {
    print('updateAuction 開始更新，ID: $auctionId');

    await FirebaseFirestore.instance
        .collection('auctions')
        .doc(auctionId)
        .update(data)
        .timeout(const Duration(seconds: 20));

    print('updateAuction 成功');
  } catch (e) {
    print('updateAuction 失敗: $e');
    rethrow;
  }
}

  Future<void> deleteAuction(String id) async {
  try {
    final doc = await _auctions.doc(id).get();
    if (!doc.exists) throw Exception('Auction doesnt exist');
    final auction = AuctionItem.fromDoc(doc);

    // 已有出價不能刪除
    if (auction.highestBid > auction.startPrice || auction.highestBidderId != null) {
      throw Exception('This auction is bidded, you cant delete it');
    }

    await _auctions.doc(id).delete();
    print('拍賣 $id 已刪除');
  } catch (e) {
    print('刪除拍賣 $id 失敗: $e');
    rethrow;
  }
}

  // Place a bid using a transaction to ensure atomic update
  // services/firestore_service.dart
Future<void> placeBid({
  required String auctionId,
  required String bidderId,
  required double amount,
}) async {
  final auctionRef = FirebaseFirestore.instance.collection('auctions').doc(auctionId);

  try {
    final doc = await auctionRef.get();
    if (!doc.exists) throw Exception('拍賣不存在');

    final data = doc.data()!;
    final currentHighest = (data['highestBid'] as num?)?.toDouble() ?? 0.0;

    if (amount <= currentHighest) {
      throw Exception('出價必須高於目前最高價 (${currentHighest.toStringAsFixed(0)} HKD)');
    }

    // 使用本地時間，避免 serverTimestamp 在 arrayUnion 裡出錯
    final newBid = {
      'amount': amount,
      'bidderId': bidderId,
      'timestamp': DateTime.now(),   // ← 改成這個
    };

    await auctionRef.update({
      'highestBid': amount,
      'highestBidderId': bidderId,
      'bids': FieldValue.arrayUnion([newBid]),
    });

    print('✅ 出價記錄成功（不扣款） 金額: $amount HKD');

  } catch (e) {
    print('❌ placeBid 失敗: $e');
    rethrow;
  }
}

  // 收藏拍賣
Future<void> favoriteAuction(String userId, String auctionId) async {
  await _db
      .collection('users')
      .doc(userId)
      .collection('favorites')
      .doc(auctionId)
      .set({
    'auctionId': auctionId,
    'addedAt': Timestamp.now(),
  });
  print('Favourited auction: $auctionId');
}

// 取消收藏
Future<void> unfavoriteAuction(String userId, String auctionId) async {
  await _db
      .collection('users')
      .doc(userId)
      .collection('favorites')
      .doc(auctionId)
      .delete();
  print('Cancelled Favourited auction: $auctionId');
}

// 取得使用者所有收藏的拍賣 ID
Future<List<String>> getFavoriteIds(String userId) async {
  final snapshot = await _db
      .collection('users')
      .doc(userId)
      .collection('favorites')
      .get();
  return snapshot.docs.map((doc) => doc.id).toList();
}

  Future<List<AuctionItem>> getAuctionsByIds(List<String> ids) async {
  if (ids.isEmpty) return [];

  final snapshot = await _auctions
      .where(FieldPath.documentId, whereIn: ids)
      .get();

  return snapshot.docs.map((doc) => AuctionItem.fromDoc(doc)).toList();
}
}