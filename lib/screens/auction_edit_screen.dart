import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/auction_item.dart';
import '../providers/auth_provider.dart';
import '../providers/auction_provider.dart';
import '../services/firestore_service.dart';
import '../services/ai_review_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'dart:typed_data';
import 'package:uuid/uuid.dart';
import 'package:firebase_storage/firebase_storage.dart';

class AuctionEditScreen extends StatefulWidget {
  final AuctionItem? existingItem;
  const AuctionEditScreen({super.key, this.existingItem});

  @override
  State<AuctionEditScreen> createState() => _AuctionEditScreenState();
}

class _AuctionEditScreenState extends State<AuctionEditScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _start = TextEditingController();
  final _buyout = TextEditingController();
  DateTime _endsAt = DateTime.now().add(const Duration(hours: 24)); // 默認24小時後結束
  XFile? _image;
  bool _isSaving = false;
  String? _selectedCategory;
  bool _canEdit = true;
  String? _selectedDeliveryMethod;

  final List<String> _deliveryOptions = ['Delivery', 'Meet up'];
  bool _enableFixedBidIncrement = false;
  final _fixedBidIncrementCtrl = TextEditingController();
  final _meetupLocationCtrl = TextEditingController();

  // AI 相關
  bool _isAnalyzingPrice = false;
  String _aiPriceSuggestion = '';
  Map<String, dynamic>? _aiResult;

  // 所有有效 Tag
  final List<String> _validCategories = [
    'Electronics', 'Fashion', 'Vehicles', 'Collectibles',
    'Home & Garden', 'Sports', 'Books', 'Art', 'Other'
  ];

  @override
  void initState() {
    super.initState();
    if (widget.existingItem != null) {
      final item = widget.existingItem!;
      _title.text = item.title;
      _desc.text = item.description;
      _start.text = item.startPrice.toStringAsFixed(0);
      _buyout.text = item.buyoutPrice?.toStringAsFixed(0) ?? '';
      _selectedCategory = item.category;
      _selectedDeliveryMethod = item.deliveryMethod;
      _endsAt = item.endsAt;
      _enableFixedBidIncrement = item.fixedBidIncrement != null;
      _fixedBidIncrementCtrl.text = item.fixedBidIncrement?.toString() ?? '';
      _meetupLocationCtrl.text = item.meetupLocation ?? '';
      _canEdit = (item.highestBid <= item.startPrice) && (item.highestBidderId == null);
    } else {
      _selectedDeliveryMethod = 'Delivery';
      _start.text = '10';
      // 新建時強制 24 小時後結束
      _endsAt = DateTime.now().add(const Duration(hours: 24));
    }
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x != null) {
      setState(() {
        _image = x;
        _isAnalyzingPrice = true;
        _aiPriceSuggestion = 'AI is analyzing new image...';
        _aiResult = null;
      });
      _analyzeImage();
    }
  }

  Future<void> _analyzeImage() async {
    if (_image == null) return;

    try {
      final bytes = await _image!.readAsBytes();
      final aiService = AiReviewService();

      final reviewResult = await aiService.reviewAuction(
        title: '',
        description: '',
        category: _selectedCategory ?? 'Other',
        imageBytes: bytes,
      );

      if (reviewResult.suggestedAction == 'reject') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('⚠️ ${reviewResult.reason}'), backgroundColor: Colors.red[900]),
          );
        }
        setState(() => _aiPriceSuggestion = '❌ 違禁物品 - 無法估價');
        return;
      }

      final priceResult = await aiService.estimatePrice(
        title: '',
        description: '',
        category: _selectedCategory ?? 'Other',
        imageBytes: bytes,
      );

      if (mounted) {
        setState(() {
          _aiResult = priceResult;
          _aiPriceSuggestion = 'AI suggest starting price: ${priceResult['priceRange']}';

          // === 自動選擇 Tag ===
          final suggestedCat = priceResult['suggestedCategory']?.toString();
          if (suggestedCat != null && _validCategories.contains(suggestedCat)) {
            _selectedCategory = suggestedCat;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _aiPriceSuggestion = 'AI analyzing failed');
    } finally {
      if (mounted) setState(() => _isAnalyzingPrice = false);
    }
  }

  void _applyAISuggestion() {
    if (_aiResult == null) return;

    setState(() {
      if (_aiResult!['suggestedStartPrice'] != null) {
        _start.text = _aiResult!['suggestedStartPrice'].toString();
      }
      if (_aiResult!['suggestedTitle'] != null) {
        _title.text = _aiResult!['suggestedTitle'].toString();
      }
      if (_aiResult!['suggestedDescription'] != null) {
        _desc.text = _aiResult!['suggestedDescription'].toString();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('AI suggestion applied to Title, Description and Starting bid')),
    );
  }

  Future<void> _save() async {
    final auth = context.read<AuthProvider>();
    if (await auth.enforceNotBanned(context, operation: 'create or edit auction')) return;

    if (!_form.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('請填寫所有必填欄位')));
      return;
    }

    if (_image == null && widget.existingItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('請選擇一張圖片')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      String imageUrl = widget.existingItem?.imageUrl ?? '';

      if (_image != null) {
        final bytes = await _image!.readAsBytes();
        final extension = _image!.name.split('.').lastOrNull ?? 'jpg';
        final fileName = '${const Uuid().v4()}.$extension';

        final ref = FirebaseStorage.instance.ref().child('auction_images/$fileName');
        final metadata = SettableMetadata(contentType: 'image/$extension');

        await ref.putData(bytes, metadata);
        imageUrl = await ref.getDownloadURL();

        final aiService = AiReviewService();
        final reviewResult = await aiService.reviewAuction(
          title: _title.text.trim(),
          description: _desc.text.trim(),
          category: _selectedCategory ?? 'Other',
          imageBytes: bytes,
        );

        if (reviewResult.suggestedAction == 'reject') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('⚠️ ${reviewResult.reason}')));
          }
          setState(() => _isSaving = false);
          return;
        }
      }

      final user = context.read<AuthProvider>().user!;
      final startPrice = double.tryParse(_start.text.trim()) ?? 10.0;

      final item = AuctionItem(
        id: widget.existingItem?.id ?? 'new',
        title: _title.text.trim(),
        description: _desc.text.trim(),
        imageUrl: imageUrl,
        sellerId: user.uid,
        startPrice: startPrice,
        buyoutPrice: _buyout.text.trim().isEmpty ? null : double.tryParse(_buyout.text.trim()),
        highestBid: widget.existingItem?.highestBid ?? startPrice,
        highestBidderId: widget.existingItem?.highestBidderId,
        createdAt: widget.existingItem?.createdAt ?? DateTime.now(),
        endsAt: _endsAt,
        category: _selectedCategory,
        deliveryMethod: _selectedDeliveryMethod ?? 'Meet up',
        fixedBidIncrement: _enableFixedBidIncrement ? double.tryParse(_fixedBidIncrementCtrl.text.trim()) : null,
        bids: [],
        status: 'active',
        meetupLocation: _selectedDeliveryMethod == 'Meet up' ? _meetupLocationCtrl.text.trim() : null,
      );

      if (widget.existingItem != null) {
        await FirestoreService().updateAuction(widget.existingItem!.id, item.toMap());
      } else {
        await FirestoreService().createAuction(item);
      }

      if (mounted) {
        context.go('/list');
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Auction created/modified successfully！')));
        context.read<AuctionProvider>().refreshAuctions();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Operation failed：$e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existingItem != null ? 'Edit auction' : 'New auction')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 圖片預覽
              if (_image != null)
                Container(
                  height: 240,
                  width: double.infinity,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: kIsWeb ? Image.network(_image!.path, fit: BoxFit.cover) : Image.file(File(_image!.path), fit: BoxFit.cover),
                  ),
                )
              else if (widget.existingItem != null)
                Container(
                  height: 240,
                  width: double.infinity,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey)),
                  child: Image.network(widget.existingItem!.imageUrl, fit: BoxFit.cover),
                )
              else
                Container(height: 240, width: double.infinity, decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey)), child: const Center(child: Text('No image selected'))),

              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: _canEdit ? _pickImage : null, icon: const Icon(Icons.camera_alt), label: const Text('Select / Change Image')),

              const SizedBox(height: 20),

              if (_isAnalyzingPrice)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Text(_aiPriceSuggestion, style: const TextStyle(fontSize: 15, color: Colors.grey)),
                    ],
                  ),
                ),

              if (_aiResult != null)
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('AI Price Check Result', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        Text('Suggested Price Range: ${_aiResult!['priceRange']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Text('Reason: ${_aiResult!['reason'] ?? 'No reason provided'}'),
                        if (_aiResult!['suggestedCategory'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('AI Suggested Tag: ${_aiResult!['suggestedCategory']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                          ),
                        const SizedBox(height: 16),
                        if (_aiResult!['referenceSources'] != null && (_aiResult!['referenceSources'] as List).isNotEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Reference Sources:', style: TextStyle(fontWeight: FontWeight.bold)),
                              ...(_aiResult!['referenceSources'] as List).map((s) => Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('• $s'))),
                            ],
                          ),
                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.auto_awesome),
                            label: const Text('Apply AI Suggestion (Title + Description + Starting Bid)'),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                            onPressed: _applyAISuggestion,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Title'), enabled: _canEdit, validator: (v) => (v ?? '').isEmpty ? 'must filled' : null),
              const SizedBox(height: 16),
              TextFormField(controller: _desc, decoration: const InputDecoration(labelText: 'Description'), maxLines: 4, enabled: _canEdit),
              const SizedBox(height: 16),
              TextFormField(controller: _start, decoration: const InputDecoration(labelText: 'Starting bid (HKD)'), keyboardType: TextInputType.number, enabled: _canEdit),
              const SizedBox(height: 16),
              TextFormField(controller: _buyout, decoration: const InputDecoration(labelText: 'Buyout price (optional)'), keyboardType: TextInputType.number, enabled: _canEdit),
              const SizedBox(height: 16),

              // Tag 下拉選單（AI 會自動選擇）
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(labelText: 'Tag', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Electronics', child: Text('Electronics')),
                  DropdownMenuItem(value: 'Fashion', child: Text('Fashion')),
                  DropdownMenuItem(value: 'Vehicles', child: Text('Vehicles')),
                  DropdownMenuItem(value: 'Collectibles', child: Text('Collectibles')),
                  DropdownMenuItem(value: 'Home & Garden', child: Text('Home & Garden')),
                  DropdownMenuItem(value: 'Sports', child: Text('Sports')),
                  DropdownMenuItem(value: 'Books', child: Text('Books')),
                  DropdownMenuItem(value: 'Art', child: Text('Art')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: _canEdit ? (value) => setState(() => _selectedCategory = value) : null,
              ),
              const SizedBox(height: 16),

              SwitchListTile(
                title: const Text('Enable fixed bid'),
                subtitle: const Text('Buyer must place bid that equals this value each time'),
                value: _enableFixedBidIncrement,
                onChanged: _canEdit ? (value) {
                  setState(() => _enableFixedBidIncrement = value);
                  if (!value) _fixedBidIncrementCtrl.clear();
                } : null,
              ),

              if (_enableFixedBidIncrement)
                TextFormField(
                  controller: _fixedBidIncrementCtrl,
                  decoration: const InputDecoration(labelText: 'Fixed bid (HKD)'),
                  keyboardType: TextInputType.number,
                  enabled: _canEdit,
                ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _selectedDeliveryMethod,
                decoration: const InputDecoration(labelText: 'Dealer Method', border: OutlineInputBorder()),
                items: _deliveryOptions.map((method) => DropdownMenuItem(value: method, child: Text(method))).toList(),
                onChanged: _canEdit ? (value) => setState(() => _selectedDeliveryMethod = value) : null,
              ),

              if (_selectedDeliveryMethod == 'Meet up')
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextFormField(
                    controller: _meetupLocationCtrl,
                    decoration: const InputDecoration(labelText: 'Meet up Location', hintText: 'e.g. Exit A, Kowloon Tong MTR Station'),
                  ),
                ),

              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(child: Text('End time: ${_endsAt.toLocal().toString().substring(0, 16)} （default 24 hrs）')),
                  if (_canEdit)
                    TextButton.icon(
                      onPressed: () async {
                        final pickedDate = await showDatePicker(context: context, initialDate: _endsAt, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                        if (pickedDate == null) return;
                        final pickedTime = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_endsAt));
                        if (pickedTime == null) return;
                        setState(() {
                          _endsAt = DateTime(pickedDate.year, pickedDate.month, pickedDate.day, pickedTime.hour, pickedTime.minute);
                        });
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Change'),
                    ),
                ],
              ),

              const SizedBox(height: 32),

              if (_canEdit)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save Auction'),
                  ),
                )
              else
                const Text('This auction is bidded, you cant change it anymore', style: TextStyle(color: Colors.orange, fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}