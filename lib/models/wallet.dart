import 'package:cloud_firestore/cloud_firestore.dart';

class Wallet {
  final String uid;
  double balance;
  final List<WalletTransaction> transactions;

  Wallet({
    required this.uid,
    this.balance = 0.0,
    this.transactions = const [],
  });

  factory Wallet.fromMap(Map<String, dynamic> data, String uid) {
    return Wallet(
      uid: uid,
      balance: (data['balance'] as num?)?.toDouble() ?? 0.0,
      transactions: (data['transactions'] as List<dynamic>? ?? [])
          .map((e) => WalletTransaction.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'balance': balance,
      'transactions': transactions.map((t) => t.toMap()).toList(),
    };
  }
}

class WalletTransaction {
  final String id;
  final String type;        // 'deposit', 'bid_hold', 'payment', 'refund', 'withdrawal'
  final double amount;
  final String description;
  final Timestamp timestamp;
  final String? relatedAuctionId;

  WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.timestamp,
    this.relatedAuctionId,
  });

  factory WalletTransaction.fromMap(Map<String, dynamic> data) {
    return WalletTransaction(
      id: data['id'] ?? '',
      type: data['type'] ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      description: data['description'] ?? '',
      timestamp: data['timestamp'] ?? Timestamp.now(),
      relatedAuctionId: data['relatedAuctionId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'amount': amount,
      'description': description,
      'timestamp': timestamp,
      'relatedAuctionId': relatedAuctionId,
    };
  }
}