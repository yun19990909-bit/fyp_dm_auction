import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/auction_item.dart';
import '../providers/auth_provider.dart';
import '../services/firestore_service.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

class AuctionDetailScreen extends StatefulWidget {
  final String auctionId;
  const AuctionDetailScreen({super.key, required this.auctionId});

  @override
  State<AuctionDetailScreen> createState() => _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends State<AuctionDetailScreen> {
  final _bidCtrl = TextEditingController();
  AuctionItem? item;
  bool _busy = true;
  String? _error;
  late Timer _timer;
  final TextEditingController reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && item != null) {
        final now = DateTime.now();
        if (now.isAfter(item!.endsAt) && item!.status == 'active') {
          _endAuction();
          timer.cancel();
        }
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      item = await FirestoreService().getAuction(widget.auctionId);
    } catch (e) {
      _error = 'Failed to load auction: $e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ====================== Auto End Auction & Settlement ======================
  Future<void> _endAuction() async {
    if (!mounted || item == null || item!.status == 'ended') return;

    try {
      final auctionRef = FirebaseFirestore.instance.collection('auctions').doc(widget.auctionId);
      await auctionRef.update({
        'status': 'ended',
        'endedAt': Timestamp.fromDate(DateTime.now()),
      });

      final auth = context.read<AuthProvider>();
      final highestBid = item!.highestBid;
      final highestBidderId = item!.highestBidderId;
      final sellerId = item!.sellerId;

      if (highestBidderId != null && sellerId != null) {
        await auth.updateWallet(
          amount: -highestBid,
          type: 'win',
          description: 'Auction win - final payment',
          auctionId: widget.auctionId,
        );

        await auth.updateWalletForUser(
          userId: sellerId,
          amount: highestBid,
          type: 'receive',
          description: 'Auction sold',
          auctionId: widget.auctionId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Auction has ended and settled.')),
        );
        await _load();
      }
    } catch (e) {
      print('Auto settlement failed: $e');
    }
  }

  // ====================== Place Bid ======================
  Future<void> _placeBid() async {
    final auth = context.read<AuthProvider>();
    if (await auth.enforceNotBanned(context, operation: 'place bid')) return;

    final user = auth.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please log in first')));
      return;
    }

    final amount = double.tryParse(_bidCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid bid')));
      return;
    }

    if (item!.fixedBidIncrement != null) {
      final minimum = item!.highestBid + item!.fixedBidIncrement!;
      if (amount < minimum) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bid must be higher than ${minimum.toStringAsFixed(0)} HKD')),
        );
        return;
      }
    }

    setState(() => _busy = true);

    try {
      await FirestoreService().placeBid(
        auctionId: widget.auctionId,
        bidderId: user.uid,
        amount: amount,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bid placed successfully! Payment will be deducted after auction ends.')),
        );
        await _load();
        _bidCtrl.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to place bid: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ====================== Buyout Logic ======================
  Future<void> _buyout() async {
    final auth = context.read<AuthProvider>();
    if (await auth.enforceNotBanned(context, operation: 'buyout')) return;

    final currentUser = auth.user;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please log in first')));
      return;
    }

    final it = item!;
    if (currentUser.uid == it.sellerId) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You cannot buy your own auction')));
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Buyout'),
        content: Text('Buy this item for \$${it.buyoutPrice!.toStringAsFixed(0)} HKD?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _busy = true);

    try {
      await FirebaseFirestore.instance.collection('auctions').doc(it.id).update({
        'highestBid': it.buyoutPrice,
        'highestBidderId': currentUser.uid,
        'endsAt': Timestamp.fromDate(DateTime.now()),
        'status': 'ended',
      });

      final buyerSuccess = await auth.updateWallet(
        amount: -it.buyoutPrice!,
        type: 'buyout',
        description: 'Buyout payment',
        auctionId: it.id,
      );

      final sellerSuccess = await auth.updateWalletForUser(
        userId: it.sellerId,
        amount: it.buyoutPrice!,
        type: 'receive',
        description: 'Buyout received',
        auctionId: it.id,
      );

      if (mounted) {
        if (buyerSuccess && sellerSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Buyout successful!')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Buyout successful, but wallet update had issues')),
          );
        }
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Buyout failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ====================== Request Refund - FIXED (Null Safety) ======================
  Future<void> _requestRefund() async {
    if (item == null) return;

    final auth = context.read<AuthProvider>();
    final currentUser = auth.user;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please log in first')));
      return;
    }

    String? reason;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Request Refund'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Please state the reason for refund:'),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Item does not match description, damaged goods...',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setStateDialog(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  reason = reasonController.text.trim();
                  Navigator.pop(context);
                },
                child: const Text('Submit Request', style: TextStyle(color: Colors.orange)),
              ),
            ],
          );
        },
      ),
    );

    reasonController.clear();

    // Fixed: Safe null check for nullable String
    if (reason == null || reason!.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a reason'), backgroundColor: Colors.orange),
        );
      }
      return;
    }

    setState(() => _busy = true);

    try {
      await FirebaseFirestore.instance.collection('refund_requests').add({
        'auctionId': item!.id,
        'buyerId': currentUser.uid,
        'sellerId': item!.sellerId,
        'amount': item!.highestBid,
        'reason': reason,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Refund request submitted. Waiting for admin review.'),
            backgroundColor: Colors.green,
          ),
        );
        await _load();
      }
    } catch (e) {
      print('Refund request failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit request: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null) return Scaffold(body: Center(child: Text('Error: $_error')));

    if (item == null) {
      return const Scaffold(body: Center(child: Text('Unable to load auction data')));
    }

    final it = item!;
    final currentUser = context.read<AuthProvider>().user;
    final isSeller = currentUser?.uid == it.sellerId;

    return Scaffold(
      appBar: AppBar(title: Text(it.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(it.imageUrl, fit: BoxFit.cover),
            ),
            const SizedBox(height: 16),
            Text(it.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(it.description ?? 'No description'),
            const SizedBox(height: 16),

            Text(
              'Current bid: \$${it.highestBid.toStringAsFixed(0)} HKD',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Ends at: ${it.endsAt.toLocal()}'),

            if (it.deliveryMethod != null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      it.deliveryMethod == 'Meet up' ? Icons.location_on : Icons.local_shipping,
                      color: it.deliveryMethod == 'Meet up' ? Colors.blue : Colors.green,
                    ),
                    title: Text(
                      it.deliveryMethod == 'Meet up' ? 'Meet-up Transaction' : 'Delivery',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: it.deliveryMethod == 'Meet up' && 
                              it.meetupLocation != null && 
                              it.meetupLocation!.isNotEmpty
                        ? Text(it.meetupLocation!)
                        : const Text('Seller will arrange delivery'),
                  ),
                ),
              ),

            const Divider(height: 32),

            if (!isSeller && it.status != 'ended')
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bidCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Your bid'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _placeBid,
                    child: const Text('Bid'),
                  ),
                ],
              ),

            if (it.buyoutPrice != null && !isSeller && it.status == 'active')
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _buyout,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    child: Text('Buy now for \$${it.buyoutPrice!.toStringAsFixed(0)}'),
                  ),
                ),
              ),

            if (!isSeller && it.status == 'ended' && it.highestBidderId == currentUser?.uid)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.request_page, color: Colors.orange),
                  label: const Text('Request Refund'),
                  onPressed: _requestRefund,
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.orange),
                ),
              ),

            if (currentUser != null && !isSeller)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.chat),
                    label: const Text('Chat with Seller'),
                    onPressed: () => context.go('/chat/${it.sellerId}'),
                  ),
                ),
              ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}