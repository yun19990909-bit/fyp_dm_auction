import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';   // 確保引入 UserProfile

class AuthService {
  final _auth = FirebaseAuth.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<UserCredential> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  // 修改後的 register 方法：註冊成功後自動建立用戶資料並設定初始錢包 1000 HKD
  Future<UserCredential> register(String email, String password) async {
    try {
      // 1. 建立 Firebase Auth 用戶
      final UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final User? user = userCredential.user;

      if (user != null) {
        // 2. 建立 UserProfile 並設定初始錢包餘額 1000 HKD
        final userProfile = UserProfile(
          uid: user.uid,
          displayName: user.displayName ?? email.split('@')[0],
          walletBalance: 1000.0,           // ← 設定初始餘額 1000 HKD
          transactions: [],                // 初始交易記錄為空
        );

        // 3. 寫入 Firestore users 集合
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set(userProfile.toMap());

        print('✅ 新用戶註冊成功！初始錢包餘額: 1000 HKD');
      }

      return userCredential;
    } catch (e) {
      print('註冊失敗: $e');
      rethrow;
    }
  }

  Future<void> signOut() => _auth.signOut();

  User? get currentUser => _auth.currentUser;
}