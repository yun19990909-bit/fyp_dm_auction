import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../models/user_profile.dart';
import 'package:flutter/material.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _auth;
  User? _user;
  UserProfile? _appUser;

  User? get user => _user;
  UserProfile? get appUser => _appUser;
  bool get isLoggedIn => _user != null;

  AuthProvider(this._auth) {
    _auth.authStateChanges().listen((u) async {
      _user = u;
      if (_user != null) {
        await _loadUserData();
      } else {
        _appUser = null;
      }
      notifyListeners();
    });
  }

  Future<void> _loadUserData() async {
    if (_user == null) return;

    print('正在載入用戶資料 UID: ${_user!.uid}');

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(_user!.uid).get();
      final data = doc.data() ?? {};

      _appUser = UserProfile.fromMap(_user!.uid, data);

      print('✅ 載入成功 - Role: ${_appUser!.role} | 餘額: ${_appUser!.walletBalance}');

    } catch (e, stack) {
      print('載入用戶資料失敗: $e');
      print('Stack: $stack');

      _appUser = UserProfile(
        uid: _user!.uid,
        displayName: _user!.displayName ?? '用戶',
        role: 'normal',
        walletBalance: 1000.0,
      );
    }

    

    notifyListeners();
  }

    // ==================== 買家/當前用戶錢包更新（扣款或加款） ====================
  Future<bool> updateWallet({
    required double amount,           // 正數 = 加款，負數 = 扣款
    required String type,
    required String description,
    String? auctionId,
  }) async {
    if (_user == null) return false;

    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(_user!.uid);

      // 原子累加餘額（關鍵修復）
      await userRef.update({
        'walletBalance': FieldValue.increment(amount),
      });

      // 新增交易記錄
      final transaction = {
        'type': type,
        'amount': amount,
        'description': description,
        'auctionId': auctionId,
        'timestamp': DateTime.now().toIso8601String(),
      };

      await userRef.update({
        'transactions': FieldValue.arrayUnion([transaction]),
      });

      await _loadUserData();   // 重新同步本地資料

      print('✅ 當前用戶錢包更新成功 | $type | 金額: $amount');
      return true;
    } catch (e) {
      print('❌ 錢包更新失敗: $e');
      return false;
    }
  }

  // ==================== 賣家收款專用（已徹底修復） ====================
  Future<bool> updateWalletForUser({
    required String userId,
    required double amount,
    required String type,
    required String description,
    String? auctionId,
  }) async {
    if (userId.isEmpty || amount <= 0) return false;

    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(userId);

      // 原子累加餘額（這就是上次修復的核心）
      await userRef.update({
        'walletBalance': FieldValue.increment(amount),
      });

      // 新增交易記錄
      final transaction = {
        'type': type,
        'amount': amount,
        'description': description,
        'auctionId': auctionId,
        'timestamp': DateTime.now().toIso8601String(),
      };

      await userRef.update({
        'transactions': FieldValue.arrayUnion([transaction]),
      });

      print('✅ 賣家收款成功 | 金額: +$amount HKD | 賣家ID: $userId');
      return true;
    } catch (e) {
      print('❌ 賣家錢包更新失敗: $e');
      return false;
    }
  }

  bool get isUserBanned {
      return _appUser?.isBanned ?? false;
    }

          // ==================== 加強版封禁檢查（已優化 blacklist 欄位不存在的問題） ====================
  Future<bool> enforceNotBanned(
    BuildContext context, {
    required String operation,
    String? sellerId,           // 如果是針對特定賣家的操作，請傳入 sellerId
  }) async {
    if (_user == null) return false;

    // 1. 先檢查系統級封禁 (isBanned) —— 管理員封禁功能在此，完全不影響
    if (_appUser?.isBanned == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Your account has been banned by admin. You cannot $operation.'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      return true; // 已封禁，阻擋操作
    }

    // 2. 如果有傳入 sellerId，檢查是否被該賣家加入黑名單（最安全的寫法）
    if (sellerId != null && sellerId.isNotEmpty) {
      try {
        final sellerDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(sellerId)
            .get();

        final data = sellerDoc.data();
        final blacklist = (data != null && data.containsKey('blacklist'))
            ? List<String>.from(data['blacklist'] ?? [])
            : <String>[];

        if (blacklist.contains(_user!.uid)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('You have been blocked by this seller. You cannot $operation.'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
          return true; // 被賣家封禁，阻擋操作
        }
      } catch (e) {
        print('檢查賣家黑名單失敗: $e');
      }
    }

    return false; // 未被封禁，可以繼續操作
  }

  // ==================== 其他原有方法 ====================
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signIn(email, password);
    } catch (e) {
      print('登入失敗: $e');
      rethrow;
    }
  }

  Future<void> register(String email, String password) async {
    try {
      await _auth.register(email, password);
    } catch (e) {
      print('註冊失敗: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
      _user = null;
      _appUser = null;
      notifyListeners();
    } catch (e) {
      print('登出失敗: $e');
    }
  }

  Future<void> refreshUserData() async {
    if (_user != null) {
      await _loadUserData();
      notifyListeners();
    }
  }

    // 更新用戶資料（收貨地址、付款方式、顯示名稱）
  Future<void> updateUserData({
    required String displayName,
    required String shippingAddress,
    required String paymentMethod,
  }) async {
    if (_user == null || _appUser == null) {
      print('更新用戶資料失敗: 未登入或資料未載入');
      return;
    }

    print('更新用戶資料 UID: ${_user!.uid}');

    try {
      _appUser!.displayName = displayName;
      _appUser!.shippingAddress = shippingAddress;
      _appUser!.paymentMethod = paymentMethod;

      await FirebaseFirestore.instance.collection('users').doc(_user!.uid).update({
        'displayName': displayName,
        'shippingAddress': shippingAddress,
        'paymentMethod': paymentMethod,
      });

      notifyListeners();
      print('✅ 用戶資料更新成功');
    } catch (e) {
      print('更新用戶資料失敗: $e');
    }
  }

  
}