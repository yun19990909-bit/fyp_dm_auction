import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;

    if (currentUser == null) {
      return const Scaffold(body: Center(child: Text('請先登入')));
    }

    final currentUid = currentUser.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('My chats')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(currentUid).snapshots(),
        builder: (context, blacklistSnapshot) {
          if (!blacklistSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          // 修復：使用 get() 安全取值
          final userDoc = blacklistSnapshot.data;
          final blacklist = userDoc != null && userDoc.exists
              ? List<String>.from(userDoc.get('blacklist') ?? [])
              : [];

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('chats')
                .where('participants', arrayContains: currentUid)
                .orderBy('lastMessageTime', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('載入錯誤: ${snapshot.error}'));
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No chats yet', style: TextStyle(fontSize: 18, color: Colors.grey)),
                      SizedBox(height: 8),
                      Text('Start a conversation with sellers!', style: TextStyle(fontSize: 14, color: Colors.grey)),
                    ],
                  ),
                );
              }

              final chatRooms = snapshot.data!.docs;

              return ListView.builder(
                itemCount: chatRooms.length,
                itemBuilder: (context, index) {
                  final chatDoc = chatRooms[index];
                  final chatData = chatDoc.data() as Map<String, dynamic>;
                  final participants = List<String>.from(chatData['participants'] ?? []);
                  final otherUid = participants.firstWhere(
                    (uid) => uid != currentUid,
                    orElse: () => '',
                  );

                  if (otherUid.isEmpty) {
                    return const ListTile(title: Text('Invalid chat'));
                  }

                  final isBlocked = blacklist.contains(otherUid);

                  final lastMessage = chatData['lastMessage'] ?? 'Start chatting!';
                  final lastTimeStamp = (chatData['lastMessageTime'] as Timestamp?)?.toDate();

                  String timeDisplay = '';
                  if (lastTimeStamp != null) {
                    final now = DateTime.now();
                    final diff = now.difference(lastTimeStamp);
                    if (diff.inDays >= 1) {
                      timeDisplay = DateFormat('MM/dd').format(lastTimeStamp);
                    } else if (diff.inHours >= 1) {
                      timeDisplay = '${diff.inHours}h ago';
                    } else {
                      timeDisplay = DateFormat('HH:mm').format(lastTimeStamp);
                    }
                  }

                  return FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance.collection('users').doc(otherUid).get(),
                    builder: (context, userSnapshot) {
                      if (userSnapshot.connectionState == ConnectionState.waiting) {
                        return const ListTile(title: Text('Loading...'));
                      }

                      String otherName = 'Unknown User';
                      String? photoUrl;

                      if (userSnapshot.hasData && userSnapshot.data!.exists) {
                        final userData = userSnapshot.data!.data() as Map<String, dynamic>?;
                        otherName = userData?['displayName'] ?? 'Unknown User';
                        photoUrl = userData?['photoUrl'];
                      }

                      return ListTile(
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.grey[700],
                          backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                          child: photoUrl == null ? Text(otherName.isNotEmpty ? otherName[0].toUpperCase() : '?') : null,
                        ),
                        title: Row(
                          children: [
                            Text(
                              otherName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (isBlocked)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'blocked',
                                  style: TextStyle(fontSize: 12, color: Colors.red),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          isBlocked ? 'The user already block you' : lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: isBlocked ? Colors.grey[600] : null),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (lastTimeStamp != null && !isBlocked)
                              Text(
                                timeDisplay,
                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                              ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 20),
                              onSelected: (value) async {
                                if (value == 'block' && !isBlocked) {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('block user'),
                                      content: Text('If you block$otherName, this user can no longer send you message or place bid on your auction'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                        TextButton(
                                          onPressed: () => Navigator.pop(context, true),
                                          child: const Text('Blocked', style: TextStyle(color: Colors.red)),
                                        ),
                                      ],
                                    ),
                                  );

                                  if (confirm == true && context.mounted) {
                                    try {
                                      await FirebaseFirestore.instance.collection('users').doc(currentUid).update({
                                        'blacklist': FieldValue.arrayUnion([otherUid]),
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('$otherName blocked'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('封鎖失敗：$e'), backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                } else if (value == 'unblock' && isBlocked) {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('unblock user?'),
                                      content: Text('Once you unblock$otherName, this user can send you message again'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                        TextButton(
                                          onPressed: () => Navigator.pop(context, true),
                                          child: const Text('unblock'),
                                        ),
                                      ],
                                    ),
                                  );

                                  if (confirm == true && context.mounted) {
                                    try {
                                      await FirebaseFirestore.instance.collection('users').doc(currentUid).update({
                                        'blacklist': FieldValue.arrayRemove([otherUid]),
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('$otherName unblocked'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('解除封鎖失敗：$e'), backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                }
                              },
                              itemBuilder: (context) => [
                                if (!isBlocked)
                                  const PopupMenuItem(
                                    value: 'block',
                                    child: Text('block user', style: TextStyle(color: Colors.red)),
                                  ),
                                if (isBlocked)
                                  const PopupMenuItem(
                                    value: 'unblock',
                                    child: Text('unblock user', style: TextStyle(color: Colors.green)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        onTap: isBlocked
                            ? null // 已封鎖時禁用點擊進入聊天室
                            : () {
                                context.go('/chat/$otherUid');
                              },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}