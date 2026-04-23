import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../providers/auction_provider.dart';
import '../widgets/auction_card.dart';
import 'bid_history_detail_screen.dart';

class MyAuctionsScreen extends StatelessWidget {
  const MyAuctionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final auctionProv = context.watch<AuctionProvider>();
    final myUid = auth.user?.uid;

    if (myUid == null) {
      return const Scaffold(body: Center(child: Text('請先登入')));
    }

    // 只顯示自己建立的拍賣
    final myAuctions = auctionProv.auctions.where((item) => item.sellerId == myUid).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('My Auctions')),
      body: myAuctions.isEmpty
          ? const Center(child: Text('You have not created any auctions yet'))
          : GridView.builder(                    // ← 改用 GridView（與 Auction List 一致）
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 280,         // 與 Auction List 一致
                mainAxisExtent: 255,             // 關鍵：固定高度，避免 unbounded 錯誤
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: myAuctions.length,
              itemBuilder: (context, index) {
                final item = myAuctions[index];

                return AuctionCard(
                  item: item,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BidHistoryDetailScreen(auctionId: item.id),
                      ),
                    );
                  },
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/edit'),
        child: const Icon(Icons.add),
      ),
    );
  }
}