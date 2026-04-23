import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

class AdminAnalyticsScreen extends StatelessWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        backgroundColor: Colors.red[900],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/admin'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Platform Analytics', 
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),

            // Real-time Stats
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('auctions').snapshots(),
              builder: (context, auctionSnap) {
                final totalAuctions = auctionSnap.data?.docs.length ?? 0;

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').snapshots(),
                  builder: (context, userSnap) {
                    final totalUsers = userSnap.data?.docs.length ?? 0;

                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('refund_requests')
                          .where('status', isEqualTo: 'pending')
                          .snapshots(),
                      builder: (context, refundSnap) {
                        final pendingRefunds = refundSnap.data?.docs.length ?? 0;

                        int active = 0;
                        double totalValue = 0.0;

                        if (auctionSnap.hasData) {
                          for (var doc in auctionSnap.data!.docs) {
                            final data = doc.data() as Map<String, dynamic>;
                            final status = (data['status'] ?? '').toString().toLowerCase();
                            final bid = (data['highestBid'] as num?)?.toDouble() ?? 0.0;
                            if (status == 'active') {
                              active++;
                              totalValue += bid;
                            }
                          }
                        }

                        return Column(
                          children: [
                            _buildStatCard('Total Users', totalUsers.toString(), Icons.people, Colors.blue),
                            _buildStatCard('Total Auctions', totalAuctions.toString(), Icons.gavel, Colors.orange),
                            _buildStatCard('Active Auctions', active.toString(), Icons.play_circle, Colors.green),
                            _buildStatCard('Pending Refunds', pendingRefunds.toString(), Icons.request_page, Colors.red),
                            _buildStatCard('Total Value in Active Auctions', '\$${totalValue.toStringAsFixed(0)}', Icons.attach_money, Colors.purple),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 40),

            const Text('Auction Status Breakdown', 
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('auctions').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const CircularProgressIndicator();

                final docs = snapshot.data!.docs;
                int active = 0, ended = 0, rejected = 0, pending = 0;

                for (var doc in docs) {
                  final status = (doc['status'] ?? 'active').toString().toLowerCase();
                  if (status == 'active') active++;
                  else if (status == 'ended') ended++;
                  else if (status == 'rejected') rejected++;
                  else if (status.contains('pending')) pending++;
                }

                return Column(
                  children: [
                    _buildProgressBar('Active', active, Colors.green, docs.length),
                    _buildProgressBar('Ended', ended, Colors.grey, docs.length),
                    _buildProgressBar('Rejected', rejected, Colors.red, docs.length),
                    _buildProgressBar('Pending Review', pending, Colors.orange, docs.length),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: color, size: 28),
        title: Text(title),
        trailing: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildProgressBar(String label, int count, Color color, int total) {
    final percent = total > 0 ? (count / total * 100).toStringAsFixed(1) : '0.0';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text('$count ($percent%)'),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total > 0 ? count / total : 0,
            backgroundColor: Colors.grey[300],
            color: color,
            minHeight: 10,
          ),
        ],
      ),
    );
  }
}