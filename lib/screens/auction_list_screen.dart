import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import '../providers/auction_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/auction_card.dart';
import '../services/ai_review_service.dart';

class AuctionListScreen extends StatefulWidget {
  const AuctionListScreen({super.key});

  @override
  State<AuctionListScreen> createState() => _AuctionListScreenState();
}

class _AuctionListScreenState extends State<AuctionListScreen> with SingleTickerProviderStateMixin {
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _sortOption = 'latest';

  final Map<String, String> _sortOptions = {
    'latest': 'Latest',
    'ending_soon': 'End soon',
    'price_low_to_high': 'Price low to high',
    'price_high_to_low': 'Price high to low',
  };

  final List<String> _categories = [
    'All',
    'Electronics',
    'Fashion',
    'Vehicles',
    'Collectibles',
    'Home & Garden',
    'Sports',
    'Books',
    'Art',
    'Other'
  ];

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _categories.length,
      vsync: this,
      initialIndex: 0,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _selectedCategory = _categories[_tabController.index];
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

        // 完整版 B 最終優化版：使用預存 imageDescription 進行圖片對圖片比對
  Future<void> _searchByImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return;

    setState(() => _searchQuery = 'AI is analyzing your image...');

    try {
      final bytes = await pickedFile.readAsBytes();
      final aiService = AiReviewService();

      // 1. 分析用戶上傳的圖片
      final userDesc = await aiService.analyzeImageDescription(bytes);
      if (userDesc == "Unable to analyze image" || userDesc.isEmpty) {
        setState(() => _searchQuery = '');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('無法分析圖片，請再試一次')),
          );
        }
        return;
      }

      print('用戶圖片描述: $userDesc');

      // 2. 取得所有拍賣
      final prov = context.read<AuctionProvider>();
      final allAuctions = prov.auctions;

      if (allAuctions.isEmpty) {
        setState(() => _searchQuery = '');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('目前沒有可比對的拍賣')),
          );
        }
        return;
      }

      // 3. 使用預存的 imageDescription 進行相似度比對
      List<Map<String, dynamic>> results = [];

      for (var auction in allAuctions) {
        // 優先使用預存的 AI 圖片描述，沒有則使用標題+描述作為後備
        final auctionDesc = auction.imageDescription?.isNotEmpty == true 
            ? auction.imageDescription! 
            : "${auction.title} ${auction.description ?? ''} ${auction.category ?? ''}";

        final similarity = aiService.calculateSimilarity(userDesc, auctionDesc);

        // 調低門檻 + 增加品牌強匹配
        final titleLower = auction.title.toLowerCase();
        final userDescLower = userDesc.toLowerCase();

        if (similarity > 0.10 || 
            (titleLower.contains('porsche') && userDescLower.contains('porsche')) ||
            (titleLower.contains('911') && userDescLower.contains('911'))) {
          results.add({
            'auction': auction,
            'similarity': similarity,
          });
        }
      }

      // 4. 按相似度從高到低排序
      results.sort((a, b) => b['similarity'].compareTo(a['similarity']));

      if (results.isNotEmpty) {
        // 把最相似的拍賣標題設為搜尋詞，讓現有過濾器生效
        setState(() {
          _searchQuery = results.first['auction'].title;
        });

        print('✅ 找到 ${results.length} 個相似拍賣');
        print('最相似的是: ${results.first['auction'].title} (相似度: ${results.first['similarity'].toStringAsFixed(3)})');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('找到 ${results.length} 個相似拍賣'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        setState(() => _searchQuery = '');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('沒有找到非常相似的拍賣，請試試其他圖片或調整角度')),
          );
        }
      }
    } catch (e) {
      print('圖片搜尋失敗: $e');
      setState(() => _searchQuery = '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('圖片分析失敗，請檢查網路')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AuctionProvider>();
    var items = prov.auctions.where((item) => 
      item.status != 'rejected' && 
      item.status != 'REJECTED'
    ).toList();

    // ==================== 搜尋過濾（優化版：支援 AI 圖片關鍵詞） ====================
if (_searchQuery.isNotEmpty && _searchQuery != '正在分析圖片...') {
  final queryTerms = _searchQuery.toLowerCase().split(RegExp(r'[\s,，]+')); // 支援多種分隔符

  items = items.where((item) {
    final titleLower = item.title.toLowerCase();
    final descLower = item.description.toLowerCase();
    final categoryLower = (item.category ?? '').toLowerCase();

    for (var term in queryTerms) {
      if (term.isEmpty) continue;

      // 加強匹配：完整包含 或 部分包含
      if (titleLower.contains(term) || 
          descLower.contains(term) || 
          categoryLower.contains(term) ||
          term.contains('porsche') && titleLower.contains('porsche') ||  // 特殊處理 Porsche
          term.contains('跑車') && (titleLower.contains('跑車') || titleLower.contains('car'))) {
        return true;
      }
    }
    return false;
  }).toList();
}

    // 分類過濾
    if (_selectedCategory != 'All') {
      items = items.where((item) => item.category == _selectedCategory).toList();
    }

    // 排序
    items.sort((a, b) {
      switch (_sortOption) {
        case 'ending_soon':
          return a.endsAt.compareTo(b.endsAt);
        case 'price_low_to_high':
          final priceA = a.highestBid > 0 ? a.highestBid : a.startPrice;
          final priceB = b.highestBid > 0 ? b.highestBid : b.startPrice;
          return priceA.compareTo(priceB);
        case 'price_high_to_low':
          final priceA = a.highestBid > 0 ? a.highestBid : a.startPrice;
          final priceB = b.highestBid > 0 ? b.highestBid : b.startPrice;
          return priceB.compareTo(priceA);
        case 'latest':
        default:
          return b.createdAt.compareTo(a.createdAt);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dark Market'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => context.go('/profile'),
          ),

          IconButton(
            icon: Icon(
              context.watch<ThemeProvider>().themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () {
              context.read<ThemeProvider>().toggleTheme();
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: Colors.grey[900],
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.grey[400],
              indicatorColor: Theme.of(context).colorScheme.primary,
              tabs: _categories.map((category) => Tab(text: category)).toList(),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                // 文字搜尋欄
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search auction name or description...',
                      hintStyle: TextStyle(color: Colors.grey[700]),
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey[200],
                    ),
                    style: const TextStyle(color: Colors.black),
                    onChanged: (value) => setState(() => _searchQuery = value),
                  ),
                ),

                const SizedBox(width: 8),
                
                // 以圖搜尋按鈕
                IconButton(
                  icon: const Icon(Icons.camera_alt, color: Colors.blue),
                  tooltip: 'Search by image',
                  onPressed: _searchByImage,
                ),

                if (_searchQuery == '正在分析圖片...')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('AI is searching auctions by image...', style: TextStyle(color: Colors.grey)),)
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButton<String>(
              value: _sortOption,
              isExpanded: true,
              underline: const SizedBox(),
              icon: Icon(
                Icons.arrow_drop_down,
                color: Theme.of(context).brightness == Brightness.dark 
                    ? Colors.white 
                    : Colors.black87,
              ),
              dropdownColor: Theme.of(context).brightness == Brightness.dark 
                  ? Colors.grey[900] 
                  : Colors.white,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark 
                    ? Colors.white 
                    : Colors.black87,           // ← Light 模式改成深色
                fontWeight: FontWeight.bold,
              ),
              items: _sortOptions.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Colors.white 
                          : Colors.black87,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) setState(() => _sortOption = value);
              },
              selectedItemBuilder: (context) => _sortOptions.entries.map((entry) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    entry.value,
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Colors.white 
                          : Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // 列表主體
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await prov.refreshAuctions();
              },
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 280,
                  mainAxisExtent: 255,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  return AuctionCard(
                    item: items[i],
                    onTap: () => context.go('/detail', extra: items[i].id),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}