import 'package:flutter/foundation.dart';

class UserProfile {
  final String uid;
  String displayName;
  String? photoUrl;
  String shippingAddress;
  String paymentMethod;
  String role;
  int completedTransactions;
  List<String> blacklist;
  double walletBalance;
  List<Map<String, dynamic>> transactions;
  bool isBanned;

  UserProfile({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.shippingAddress = '',
    this.paymentMethod = '',
    this.role = 'normal',
    this.completedTransactions = 0,
    this.blacklist = const [],
    this.walletBalance = 1000.0,
    this.transactions = const [],
    this.isBanned = false,
  });

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: uid,
      displayName: data['displayName']?.toString() ?? '用戶',
      photoUrl: data['photoUrl']?.toString(),
      shippingAddress: data['shippingAddress']?.toString() ?? '',
      paymentMethod: data['paymentMethod']?.toString() ?? '',
      role: data['role']?.toString() ?? 'normal',
      completedTransactions: (data['completedTransactions'] as num?)?.toInt() ?? 0,
      blacklist: List<String>.from(data['blacklist'] ?? []),
      walletBalance: (data['walletBalance'] as num?)?.toDouble() ?? 1000.0,
      transactions: (data['transactions'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
      isBanned: data['isBanned'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'shippingAddress': shippingAddress,
      'paymentMethod': paymentMethod,
      'role': role,
      'completedTransactions': completedTransactions,
      'blacklist': blacklist,
      'walletBalance': walletBalance,
      'transactions': transactions,
      'isBanned': isBanned,
    };
  }

  bool get isAdmin => role == 'admin';
}