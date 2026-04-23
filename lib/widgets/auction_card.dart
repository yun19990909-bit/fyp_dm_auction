import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/auction_item.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/auth_provider.dart';
import '../providers/auction_provider.dart';

class AuctionCard extends StatefulWidget {
  final AuctionItem item;
  final VoidCallback onTap;

  const AuctionCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  State<AuctionCard> createState() => _AuctionCardState();
}

class _AuctionCardState extends State<AuctionCard> {
  bool _isFavorited = false;

  @override
  void initState() {
    super.initState();
    _syncFavoriteStatus();
  }

  void _syncFavoriteStatus() {
    final provider = context.read<AuctionProvider>();
    setState(() {
      _isFavorited = provider.isFavorited(widget.item.id);
    });
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this auction?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      try {
        await FirebaseFirestore.instance.collection('auctions').doc(widget.item.id).delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Auction deleted successfully')),
        );
        context.read<AuctionProvider>().refreshAuctions();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _isFavorited = context.watch<AuctionProvider>().isFavorited(widget.item.id);
    final auth = context.watch<AuthProvider>();
    final provider = context.watch<AuctionProvider>();
    final currentUserUid = auth.user?.uid;

    final isOwnAuction = currentUserUid != null && currentUserUid == widget.item.sellerId;
    final canDelete = isOwnAuction &&
        (widget.item.highestBid <= widget.item.startPrice) &&
        (widget.item.highestBidderId == null || widget.item.highestBidderId!.isEmpty);

    final remaining = widget.item.endsAt.difference(DateTime.now());
    final isEnded = remaining.isNegative || widget.item.status == 'ended';

    String timeText = isEnded ? 'Ended' : '${remaining.inHours}h ${remaining.inMinutes % 60}m';
    Color timeColor = isEnded ? Colors.red : (remaining.inHours < 24 ? Colors.orange : Colors.green);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.hardEdge,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      child: InkWell(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 圖片區域
            Stack(
              children: [
                SizedBox(
                  height: 155,
                  width: double.infinity,
                  child: CachedNetworkImage(
                    imageUrl: widget.item.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey[200],
                      child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                    errorWidget: (context, url, error) => const Icon(Icons.error, size: 40),
                  ),
                ),

                // 愛心按鈕
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    child: IconButton(
                      icon: Icon(
                        _isFavorited ? Icons.favorite : Icons.favorite_border,
                        color: _isFavorited ? Colors.red : Colors.white,
                        size: 20,
                      ),
                      onPressed: () async {
                        final user = auth.user;
                        if (user == null) return;
                        await provider.toggleFavorite(widget.item.id, user.uid);
                        setState(() => _isFavorited = provider.isFavorited(widget.item.id));
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    ),
                  ),
                ),

                // 編輯按鈕
                if (isOwnAuction)
                  Positioned(
                    top: 8,
                    right: 48,
                    child: Container(
                      decoration: BoxDecoration(color: Colors.blue.withOpacity(0.8), shape: BoxShape.circle),
                      child: IconButton(
                        icon: const Icon(Icons.edit, color: Colors.white, size: 18),
                        onPressed: () => context.go('/edit', extra: widget.item),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      ),
                    ),
                  ),

                // 刪除按鈕
                if (canDelete)
                  Positioned(
                    top: 8,
                    right: 88,
                    child: Container(
                      decoration: BoxDecoration(color: Colors.red.withOpacity(0.8), shape: BoxShape.circle),
                      child: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.white, size: 18),
                        onPressed: () => _confirmDelete(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      ),
                    ),
                  ),

                // 已結束標籤
                if (isEnded)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('Ended', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),

            // 文字區域（已徹底修正長標題溢出）
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 標題 - 關鍵修正
                    Flexible(
                      child: Text(
                        widget.item.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              height: 1.3,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // 價格
                    Text(
                      '${widget.item.highestBid > 0 ? widget.item.highestBid.toStringAsFixed(0) : widget.item.startPrice.toStringAsFixed(0)} HKD',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),

                    // 剩餘時間
                    Text(
                      timeText,
                      style: TextStyle(fontSize: 11, color: timeColor),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}