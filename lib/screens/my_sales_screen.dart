import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../models/auction_item.dart';
import 'bid_history_detail_screen.dart';

class MySalesManagementScreen extends StatefulWidget {
  const MySalesManagementScreen({super.key});

  @override
  State<MySalesManagementScreen> createState() => _MySalesManagementScreenState();
}

class _MySalesManagementScreenState extends State<MySalesManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;
    if (currentUser == null) {
      return const Scaffold(body: Center(child: Text('請先登入')));
    }

    final currentUid = currentUser.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Trade history')),
      body: Column(
        children: [
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'My bids/buyout'),
              Tab(text: 'My selling'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildMyBids(currentUid),      // Tab 1: 我的出價
                _buildMySales(currentUid),     // Tab 2: 我的賣出
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== Tab 1: 我的出價 (買家視角) ====================
Widget _buildMyBids(String currentUid) {
  return StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance
        .collection('auctions')
        .orderBy('createdAt', descending: true)
        .snapshots(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }

      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
        return const Center(child: Text('You havent bid or buyout on any auction yet'));
      }

      // 過濾條件加強：包含正常出價 + Buyout 贏得的拍賣
      final myBiddedAuctions = snapshot.data!.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final bids = data['bids'] as List<dynamic>? ?? [];

        // 條件1：有我的正常出價記錄
        final hasMyBid = bids.any((b) => b is Map && b['bidderId'] == currentUid);

        // 條件2：透過 Buyout 贏得的拍賣（status == ended 且我是最高出價者）
        final isMyBuyout = data['highestBidderId'] == currentUid && 
                          data['status'] == 'ended';

        return hasMyBid || isMyBuyout;
      }).toList();

      if (myBiddedAuctions.isEmpty) {
        return const Center(child: Text('You havent place bid on any auction yet'));
      }

      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: myBiddedAuctions.length,
        itemBuilder: (context, index) {
          final auction = AuctionItem.fromDoc(myBiddedAuctions[index]);

          // 找到用戶自己的出價記錄（如果是 Buyout 則使用最高價）
          final myBid = auction.bids.firstWhere(
            (b) => b is Map && b['bidderId'] == currentUid,
            orElse: () => {'amount': auction.highestBid},   // Buyout 情況使用最高價
          );

          final myAmount = (myBid['amount'] as num?)?.toDouble() ?? auction.highestBid;
          final isHighestBidder = auction.highestBidderId == currentUid;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text(auction.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('My bids/buyout: ${myAmount.toStringAsFixed(0)} HKD'),
                  Text(
                    isHighestBidder ? '1st place ✅' : '1st place: ${auction.highestBid.toStringAsFixed(0)} HKD',
                    style: TextStyle(
                      color: isHighestBidder ? Colors.green : Colors.orange,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (auction.status == 'ended')
                    const Text('Ended', style: TextStyle(color: Colors.grey)),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.chat, color: Colors.blue),
                onPressed: () => context.go('/chat/${auction.sellerId}'),
              ),
              onTap: () => context.go('/detail', extra: auction.id),
            ),
          );
        },
      );
    },
  );
}

  // ==================== Tab 2: 我的賣出 (賣家視角) ====================
  Widget _buildMySales(String currentUid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('auctions')
          .where('sellerId', isEqualTo: currentUid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('You havent creat any auction yet'));
        }

        double totalIncome = 0.0;
        for (var doc in snapshot.data!.docs) {
          final highestBid = (doc['highestBid'] as num?)?.toDouble() ?? 0.0;
          if (doc['status'] == 'ended' && doc['highestBidderId'] != null) {
            totalIncome += highestBid;
          }
        }

        return Column(
          children: [
            // 總收入統計
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.green.shade50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.attach_money, color: Colors.green, size: 28),
                  const SizedBox(width: 8),
                  Text(
                    'Total income: ${totalIncome.toStringAsFixed(0)} HKD',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final auction = AuctionItem.fromDoc(snapshot.data!.docs[index]);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      title: Text(auction.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        auction.status == 'ended'
                            ? 'Ended • final price ${auction.highestBid.toStringAsFixed(0)} HKD'
                            : 'on going • highest price ${auction.highestBid.toStringAsFixed(0)} HKD',
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BidHistoryDetailScreen(auctionId: auction.id),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}