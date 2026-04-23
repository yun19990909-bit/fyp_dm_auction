import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.appUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('請先登入')));
    }

    // 優化後的交易記錄：同一個拍賣只顯示最終成交記錄
    final uniqueTransactions = _getFinalTransactions(user.transactions);

    return Scaffold(
      appBar: AppBar(title: const Text('My wallet')),
      body: Column(
        children: [
          // 餘額總覽
          Container(
            padding: const EdgeInsets.all(24),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Column(
              children: [
                const Text('Balance', style: TextStyle(fontSize: 16, color: Colors.green)),
                const SizedBox(height: 8),
                Text(
                  '${user.walletBalance.toStringAsFixed(2)} HKD',
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // 交易記錄列表
          Expanded(
            child: uniqueTransactions.isEmpty
                ? const Center(child: Text('There is no trade history yet.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: uniqueTransactions.length,
                    itemBuilder: (context, index) {
                      final tx = uniqueTransactions[index];
                      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                      final isDebit = amount < 0;
                      final description = tx['description']?.toString() ?? 'Trade';

                      // 安全解析時間
                      DateTime timestamp = DateTime.now();
                      final ts = tx['timestamp'];
                      if (ts is String) {
                        try {
                          timestamp = DateTime.parse(ts);
                        } catch (_) {}
                      } else if (ts is DateTime) {
                        timestamp = ts;
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isDebit ? Colors.red.shade100 : Colors.green.shade100,
                            child: Icon(
                              isDebit ? Icons.arrow_downward : Icons.arrow_upward,
                              color: isDebit ? Colors.red : Colors.green,
                            ),
                          ),
                          title: Text(
                            description,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            DateFormat('yyyy-MM-dd HH:mm').format(timestamp),
                            style: const TextStyle(color: Colors.grey),
                          ),
                          trailing: Text(
                            '${isDebit ? "" : "+"}${amount.toStringAsFixed(0)} HKD',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDebit ? Colors.red : Colors.green,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

      List<Map<String, dynamic>> _getFinalTransactions(List<Map<String, dynamic>> allTx) {
    final Map<String, Map<String, dynamic>> finalMap = {};

    for (var tx in allTx) {
      final auctionId = tx['auctionId']?.toString();
      if (auctionId == null) continue;

      final type = tx['type']?.toString() ?? '';

      // 保留所有與退款相關的記錄
      if (type == 'refund' || type == 'refund_out' || type == 'buyout' || type == 'win') {
        finalMap[auctionId] = tx;
      } else if (!finalMap.containsKey(auctionId)) {
        finalMap[auctionId] = tx;
      }
    }

    final result = finalMap.values.toList()
      ..sort((a, b) {
        final timeA = _parseTimestamp(a['timestamp']);
        final timeB = _parseTimestamp(b['timestamp']);
        return timeB.compareTo(timeA);
      });

    return result;
  }

  DateTime _parseTimestamp(dynamic ts) {
    if (ts is DateTime) return ts;
    if (ts is String) {
      try {
        return DateTime.parse(ts);
      } catch (_) {}
    }
    return DateTime.now();
  }
}