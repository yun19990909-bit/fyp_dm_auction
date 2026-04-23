import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../models/chat_message.dart';

class ChatScreen extends StatefulWidget {
  final String sellerUid;
  final String auctionId; // 可選：關聯拍賣品

  const ChatScreen({
    super.key,
    required this.sellerUid,
    required this.auctionId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  String get chatId {
    final currentUid = context.read<AuthProvider>().user!.uid;
    final uids = [currentUid, widget.sellerUid]..sort();
    return uids.join('_'); // 保證順序一致
  }

  Future<void> _sendMessage() async {
    
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) return;

    final auth = context.read<AuthProvider>();
    
    if (await auth.enforceNotBanned(context, operation: 'send message')) return;
    final currentUser = auth.user!;
    final sellerUid = widget.sellerUid;

    try {
      // 先檢查對方是否把你加入黑名單
      final receiverDoc = await FirebaseFirestore.instance.collection('users').doc(sellerUid).get();
      final receiverBlacklist = List<String>.from(receiverDoc.data()?['blacklist'] ?? []);

      if (receiverBlacklist.contains(currentUser.uid)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('The user already block u, u cant send message'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      final message = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderUid: currentUser.uid,
        text: text,
        timestamp: Timestamp.now(),
      );

      // 建立或更新聊天室元資料
      await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
        'participants': [currentUser.uid, sellerUid],
        'lastMessage': text,
        'lastMessageTime': Timestamp.now(),
      }, SetOptions(merge: true));

      // 寫入訊息
      await FirebaseFirestore.instance
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .doc(message.id)
          .set(message.toMap());

      _messageCtrl.clear();

      // 自動滾動到底部
      _scrollToBottom();
    } catch (e) {
      print('發送失敗: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('發送失敗：$e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user!;

    return Scaffold(
      appBar: AppBar(
        title: Text('Talk to seller'),
      ),
      body: Column(
        children: [
          // 訊息列表（新訊息在底部）
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .doc(chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('載入錯誤: ${snapshot.error}'));
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No chats yet.'));
                }

                final messages = snapshot.data!.docs.map((doc) {
                  return ChatMessage.fromMap(doc.data() as Map<String, dynamic>, doc.id);
                }).toList();

                return ListView.builder(
                  controller: _scrollCtrl,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderUid == currentUser.uid;

                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: isMe ? Theme.of(context).colorScheme.primary : Colors.grey[800],
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          msg.text,
                          style: TextStyle(color: isMe ? Colors.white : Colors.white70),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // 輸入框
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageCtrl,
                    decoration: InputDecoration(
                      hintText: 'Enter message...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                      filled: true,
                      fillColor: Colors.grey[800],
                    ),
                    minLines: 1,
                    maxLines: 4,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.blue),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}