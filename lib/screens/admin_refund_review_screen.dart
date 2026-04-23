import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import 'package:go_router/go_router.dart';


class AdminRefundReviewScreen extends StatefulWidget {
  const AdminRefundReviewScreen({super.key});

  @override
  State<AdminRefundReviewScreen> createState() => _AdminRefundReviewScreenState();
}

class _AdminRefundReviewScreenState extends State<AdminRefundReviewScreen> {
  bool _showApproved = false; // false = 待審核，true = 已審核

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Refund Review'),
        backgroundColor: Colors.red[900],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/admin'),
        ),
        actions: [
          TextButton.icon(
            icon: Icon(_showApproved ? Icons.pending : Icons.check_circle),
            label: Text(_showApproved ? 'Unreview' : 'Reviewed'),
            onPressed: () => setState(() => _showApproved = !_showApproved),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('refund_requests')
            .where('status', isEqualTo: _showApproved ? 'approved' : 'pending')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('載入錯誤: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                _showApproved ? 'no ticket yet' : 'no refund ticket yet',
                style: const TextStyle(fontSize: 18),
              ),
            );
          }

          final requests = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final data = requests[index].data() as Map<String, dynamic>;
              final requestId = requests[index].id;
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.request_page, color: Colors.orange, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Auction ID: ${data['auctionId'] ?? 'unknown'}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          if (createdAt != null)
                            Text(
                              DateFormat('MM/dd HH:mm').format(createdAt),
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('buyer UID: ${data['buyerId'] ?? 'Unknown'}'),
                      Text('Cash: ${data['amount'] ?? 0} HKD'),
                      const SizedBox(height: 8),
                      Text(
                        'reason:${data['reason'] ?? 'undefined'}',
                        style: const TextStyle(color: Colors.grey, height: 1.4),
                      ),
                      const SizedBox(height: 20),

                      if (!_showApproved) // 只在待審核時顯示按鈕
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.check),
                                label: const Text('Approve'),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                                onPressed: () => _approveRefund(requestId, data),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.close),
                                label: const Text('Rejected'),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                onPressed: () => _rejectRefund(requestId),
                              ),
                            ),
                          ],
                        ),
                      if (_showApproved)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            data['status'] == 'approved' ? '✅ approved' : '❌ rejected',
                            style: TextStyle(
                              color: data['status'] == 'approved' ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

      // 正確版批准退款 - 從賣家扣款 + 加回買家錢包
    // 最終版：確保買家和賣家交易記錄都能顯示
  Future<void> _approveRefund(String requestId, Map<String, dynamic> data) async {
    final buyerId = data['buyerId']?.toString();
    final sellerId = data['sellerId']?.toString();
    final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
    final auctionId = data['auctionId']?.toString() ?? 'unknown';
    final reason = data['reason']?.toString() ?? 'no reason';

    print('=== 批准退款開始 ===');
    print('買家 UID: $buyerId');
    print('賣家 UID: $sellerId');
    print('金額: $amount');

    if (buyerId == null || sellerId == null || amount <= 0) return;

    try {
      final auth = context.read<AuthProvider>();

      // 更新退款申請狀態
      await FirebaseFirestore.instance.collection('refund_requests').doc(requestId).update({
        'status': 'approved',
        'reviewedAt': FieldValue.serverTimestamp(),
      });

      // 賣家扣款 + 記錄
      await auth.updateWalletForUser(
        userId: sellerId,
        amount: -amount,
        type: 'refund_out',
        description: 'refund to buyer - Auction $auctionId (${reason})',
        auctionId: auctionId,
      );

      // 買家加款 + 記錄
      await auth.updateWalletForUser(
        userId: buyerId,
        amount: amount,
        type: 'refund',
        description: 'refund - Auction $auctionId',
        auctionId: auctionId,
      );

      print('✅ refund approved');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ refund approve, refund message should shows up in wallet'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      print('批准退款失敗: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('批准失敗: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // 拒絕退款
  Future<void> _rejectRefund(String requestId) async {
    try {
      await FirebaseFirestore.instance.collection('refund_requests').doc(requestId).update({
        'status': 'rejected',
        'reviewedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('refund ticket has been rejected')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('拒絕失敗: $e')),
        );
      }
    }
  }
}