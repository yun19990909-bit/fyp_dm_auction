import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class MyRefundsScreen extends StatelessWidget {
  const MyRefundsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('請先登入')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My refunds')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('refund_requests')
            .where('buyerId', isEqualTo: currentUser.uid)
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
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('There is no refunds ticket yet'),
                  Text('Tickets will be shown here', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          final refunds = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: refunds.length,
            itemBuilder: (context, index) {
              final refund = refunds[index].data() as Map<String, dynamic>;
              final status = refund['status'] ?? 'pending';
              final amount = (refund['amount'] as num?)?.toDouble() ?? 0.0;
              final createdAt = (refund['createdAt'] as Timestamp?)?.toDate();

              Color statusColor = Colors.orange;
              String statusText = 'reviewing';

              if (status == 'approved') {
                statusColor = Colors.green;
                statusText = 'Approved';
              } else if (status == 'rejected') {
                statusColor = Colors.red;
                statusText = 'Rejected';
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: statusColor.withOpacity(0.1),
                    child: Icon(Icons.request_page, color: statusColor),
                  ),
                  title: Text('Refund cash: ${amount.toStringAsFixed(0)} HKD'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('reason: ${refund['reason'] ?? '無'}'),
                      if (createdAt != null)
                        Text('submit time: ${createdAt.toString().substring(0, 16)}'),
                    ],
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}