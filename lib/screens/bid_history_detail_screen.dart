import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import 'package:provider/provider.dart';

class BidHistoryDetailScreen extends StatelessWidget {
  final String auctionId;

  const BidHistoryDetailScreen({super.key, required this.auctionId});

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;

    return Scaffold(
      appBar: AppBar(title: const Text('出價歷史詳細')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('auctions')
            .doc(auctionId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('找不到此拍賣'));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          final title = data['title'] ?? '無標題';
          final highestBid = (data['highestBid'] as num?)?.toDouble() ?? 0.0;
          final imageUrl = data['imageUrl'] ?? '';

          final bidsRaw = data['bids'] ?? [];
          final List<Map<String, dynamic>> bids = bidsRaw is List
              ? bidsRaw.cast<Map<String, dynamic>>()
              : [];

          bids.sort((a, b) {
            final timeA = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
            final timeB = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
            return timeB.compareTo(timeA);
          });

          return Column(
            children: [
              // 基本資訊
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (imageUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(imageUrl, height: 200, width: double.infinity, fit: BoxFit.cover),
                      ),
                    const SizedBox(height: 16),
                    Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                      '最終成交價: ${highestBid.toStringAsFixed(0)} HKD',
                      style: const TextStyle(fontSize: 20, color: Colors.green, fontWeight: FontWeight.bold),
                    ),
                    Text('總出價次數: ${bids.length} 次', style: const TextStyle(color: Colors.grey)),
                  ],
                ),
              ),

              const Divider(height: 1),

              // 出價列表
              Expanded(
                child: bids.isEmpty
                    ? const Center(child: Text('目前還沒有出價記錄'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: bids.length,
                        itemBuilder: (context, index) {
                          final bid = bids[index];
                          final amount = (bid['amount'] as num?)?.toDouble() ?? 0.0;
                          final timestamp = (bid['timestamp'] as Timestamp?)?.toDate();
                          final bidderUid = bid['bidderId'] as String? ?? '';

                          final bidderDisplay = bidderUid.length > 8 
                              ? '${bidderUid.substring(0, 8)}...' 
                              : bidderUid;

                          final isLatest = index == 0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: isLatest ? Colors.orange.shade50 : null,
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              leading: CircleAvatar(
                                backgroundColor: isLatest ? Colors.orange : Colors.grey[700],
                                child: const Icon(Icons.arrow_upward, color: Colors.white),
                              ),
                              title: Text(
                                '${amount.toStringAsFixed(0)} HKD',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  color: isLatest ? Colors.orange[700] : null,
                                ),
                              ),
                              subtitle: Text(
                                '出價者: $bidderDisplay\n'
                                '時間: ${timestamp != null ? DateFormat('yyyy-MM-dd HH:mm').format(timestamp) : '未知時間'}',
                              ),
                              trailing: isLatest 
                                  ? const Text('最新', style: TextStyle(color: Colors.orange))
                                  : null,
                              onTap: bidderUid.isNotEmpty 
                                  ? () => context.go('/chat/$bidderUid')   // ← 點擊跳轉聊天室
                                  : null,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}