import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  final _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  Future<String> uploadAuctionImage(File file) async {
    final id = _uuid.v4();
    final ref = _storage.ref().child('auction_images/$id.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<String> uploadAuctionImageFromBytes(
    Uint8List bytes,
    String originalName, {
    String? contentType,  // 可選：指定 MIME type，如 'image/jpeg'
  }) async {
    try {
      // 取得副檔名（預防 originalName 沒有副檔名）
      final extension = originalName.split('.').lastOrNull ?? 'jpg';
      final fileName = '${_uuid.v4()}.$extension';

      final ref = _storage.ref().child('auction_images/$fileName');

      // 設定 metadata，讓瀏覽器正確識別圖片
      final metadata = SettableMetadata(
        contentType: contentType ?? 'image/$extension',
      );

      // 使用 putData 上傳 bytes（Web 和行動都支援）
      final uploadTask = ref.putData(bytes, metadata);
      await uploadTask.whenComplete(() {});

      return await ref.getDownloadURL();
    } catch (e) {
      print('Storage 上傳失敗: $e');
      rethrow;  // 讓畫面 catch 到錯誤並顯示
    }
  }
}