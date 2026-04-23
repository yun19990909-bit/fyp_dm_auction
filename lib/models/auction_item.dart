import 'package:cloud_firestore/cloud_firestore.dart';

class AuctionItem {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String sellerId;
  final double startPrice;
  final double? buyoutPrice;
  final double highestBid;
  final String? highestBidderId;
  final DateTime createdAt;
  final DateTime endsAt;
  final String? category;
  final String deliveryMethod;
  final String? meetupLocation;
  final double? fixedBidIncrement;
  final List<dynamic> bids;

  // 審核相關欄位
  final String status;              // pending_review / active / rejected / ended
  final String reviewStatus;        // auto_pending / auto_approved / manual_review / rejected
  final String? autoReviewReason; 
  final String? imageDescription;  

  bool isFavorited = false;

  AuctionItem({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.sellerId,
    required this.startPrice,
    this.buyoutPrice,
    this.highestBid = 0.0,
    this.highestBidderId,
    required this.createdAt,
    required this.endsAt,
    this.category,
    this.deliveryMethod = 'Delivery',
    this.meetupLocation,
    this.fixedBidIncrement,
    this.bids = const [],
    this.status = 'pending_review',           // 預設待審核
    this.reviewStatus = 'auto_pending',
    this.autoReviewReason,
    this.imageDescription,
  });

  // 從 Firestore 文件轉換
  factory AuctionItem.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return AuctionItem(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      sellerId: data['sellerId'] ?? '',
      startPrice: (data['startPrice'] as num?)?.toDouble() ?? 0.0,
      buyoutPrice: (data['buyoutPrice'] as num?)?.toDouble(),
      highestBid: (data['highestBid'] as num?)?.toDouble() ?? 0.0,
      highestBidderId: data['highestBidderId'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endsAt: (data['endsAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      category: data['category'],
      deliveryMethod: data['deliveryMethod'] ?? 'Delivery',
      meetupLocation: data['meetupLocation'],
      fixedBidIncrement: (data['fixedBidIncrement'] as num?)?.toDouble(),
      bids: data['bids'] ?? [],
      status: data['status'] ?? 'pending_review',
      reviewStatus: data['reviewStatus'] ?? 'auto_pending',
      autoReviewReason: data['autoReviewReason'],
      imageDescription: data['imageDescription'],
    );
  }

  // 轉成 Map 存到 Firestore
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'sellerId': sellerId,
      'startPrice': startPrice,
      'buyoutPrice': buyoutPrice,
      'highestBid': highestBid,
      'highestBidderId': highestBidderId,
      'createdAt': Timestamp.fromDate(createdAt),
      'endsAt': Timestamp.fromDate(endsAt),
      'category': category,
      'deliveryMethod': deliveryMethod,
      'meetupLocation': meetupLocation,
      'fixedBidIncrement': fixedBidIncrement,
      'bids': bids,
      'status': status,
      'reviewStatus': reviewStatus,
      'autoReviewReason': autoReviewReason,
      'imageDescription': imageDescription,
    };
  }
}