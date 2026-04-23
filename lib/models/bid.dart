import 'package:cloud_firestore/cloud_firestore.dart';

class BidModel {
  final String id;
  final String auctionId;
  final String bidderId;
  final double amount;
  final DateTime createdAt;

  BidModel({
    required this.id,
    required this.auctionId,
    required this.bidderId,
    required this.amount,
    required this.createdAt,
  });

  factory BidModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return BidModel(
      id: doc.id,
      auctionId: d['auctionId'],
      bidderId: d['bidderId'],
      amount: (d['amount']).toDouble(),
      createdAt: (d['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'auctionId': auctionId,
        'bidderId': bidderId,
        'amount': amount,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}