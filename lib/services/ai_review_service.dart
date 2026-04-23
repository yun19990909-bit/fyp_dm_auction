import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:typed_data';
import 'dart:math';  

class AiReviewResult {
  final bool isSafe;
  final String riskLevel;
  final String reason;
  final String suggestedAction;

  AiReviewResult({
    required this.isSafe,
    required this.riskLevel,
    required this.reason,
    required this.suggestedAction,
  });
}

class AiReviewService {
  static const String _apiKey = 'xai-mRVMT5B51kOKiaX0ZQm1djnv2qQh5qqu7H7qfS1G2HMs2SisvRgie6krCY7z3aV9TC50pCmQDfQwRyeH';
  static const String _model = 'grok-4.20-0309-reasoning';

  Future<AiReviewResult> reviewAuction({
    required String title,
    required String description,
    required String category,
    Uint8List? imageBytes,
  }) async {
    try {
      print('=== 開始 AI 圖文審核 (Grok) ===');
      print('標題: $title');
      print('分類: $category');
      print('是否有圖片: ${imageBytes != null}');

      final prompt = '''
你是一位嚴格遵守香港法律的二手交易平台內容審核員，請同時審核文字和圖片。

標題: $title
分類: $category
描述: $description

香港海關主要違禁/管制物品包括：
- 槍械、彈藥、武器、仿製槍
- 毒品、精神藥物
- 瀕危野生動植物製品
- 假冒偽劣、侵權物品
- 色情、淫褻物品
- 煙火、爆炸品

請綜合文字和圖片內容判斷：
- 如果圖片或文字明顯涉及違禁物品 → reject
- 如果可疑或無法確定 → manual_review
- 正常合法物品 → approve

請以純 JSON 格式回應，不要有任何額外文字：
{
  "isSafe": true/false,
  "riskLevel": "low/medium/high",
  "reason": "審核理由（請用中文簡短說明）",
  "suggestedAction": "approve / manual_review / reject"
}
''';

      List<dynamic> contentList = [
        {"type": "text", "text": prompt}
      ];

      if (imageBytes != null) {
        final base64Image = base64Encode(imageBytes);
        contentList.add({
          "type": "image_url",
          "image_url": {"url": "data:image/jpeg;base64,$base64Image"}
        });
      }

      final response = await http.post(
        Uri.parse('https://api.x.ai/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          "model": _model,
          "messages": [{"role": "user", "content": contentList}],
          "temperature": 0.1,
          "max_tokens": 500,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;

        final jsonStart = content.indexOf('{');
        final jsonEnd = content.lastIndexOf('}') + 1;
        final jsonStr = content.substring(jsonStart, jsonEnd);

        final result = jsonDecode(jsonStr);

        print('AI 圖文審核完成 → isSafe: ${result['isSafe']}, Action: ${result['suggestedAction']}');

        return AiReviewResult(
          isSafe: result['isSafe'] ?? false,
          riskLevel: (result['riskLevel'] ?? 'medium').toString(),
          reason: (result['reason'] ?? '未提供原因').toString(),
          suggestedAction: (result['suggestedAction'] ?? 'manual_review').toString(),
        );
      } else {
        print('API 錯誤: ${response.statusCode} ${response.body}');
        return AiReviewResult(
          isSafe: false,
          riskLevel: 'high',
          reason: 'AI 服務暫時無法使用',
          suggestedAction: 'manual_review',
        );
      }
    } catch (e) {
      print('AI 審核異常: $e');
      return AiReviewResult(
        isSafe: false,
        riskLevel: 'high',
        reason: 'AI 審核過程發生錯誤',
        suggestedAction: 'manual_review',
      );
    }
  }

  // ==================== 圖片搜尋功能 ====================
  Future<List<String>> searchByImage({
    required Uint8List imageBytes,
    String? userQuery,
  }) async {
    try {
      print('=== 開始 AI 圖片搜尋 ===');

      final prompt = '''
請詳細描述這張圖片中的物品，適合用在二手拍賣平台上搜尋。

重點描述：
- 物品類型（例如：汽車、手機、衣服、玩具等）
- 顏色、品牌、外觀特徵
- 可能的用途或類別

${userQuery != null && userQuery.isNotEmpty ? '用戶額外描述: $userQuery' : ''}

請直接回應一段簡潔的搜尋關鍵詞（最多 30 字），不要有額外解釋。
例如："紅色跑車、Ferrari、跑車模型、玩具車"
''';

      final base64Image = base64Encode(imageBytes);

      final response = await http.post(
        Uri.parse('https://api.x.ai/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          "model": _model,
          "messages": [
            {
              "role": "user",
              "content": [
                {"type": "text", "text": prompt},
                {
                  "type": "image_url",
                  "image_url": {"url": "data:image/jpeg;base64,$base64Image"}
                }
              ]
            }
          ],
          "temperature": 0.3,
          "max_tokens": 150,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;

        print('AI 圖片分析結果: $content');

        return content
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      } else {
        print('AI 圖片搜尋 API 錯誤: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('AI 圖片搜尋異常: $e');
      return [];
    }
  }

  // ==================== AI 智能估價（已加入 suggestedCategory） ====================
  Future<Map<String, dynamic>> estimatePrice({
    required String title,
    required String description,
    required String category,
    Uint8List? imageBytes,
  }) async {
    try {
      print('=== 開始 AI 智能估價（生成 Title + Description + Category） ===');

      final prompt = '''
你是一位專業的香港二手拍賣市場估價專家，請根據圖片和以下資訊生成最適合拍賣的內容。

標題: $title
分類: $category
描述: $description

請生成：
- 吸引人的拍賣標題
- 詳細吸引買家的描述
- 合理的起始價與買斷價區間
- 最合適的分類（Tag）

請**只回傳純 JSON**，不要有任何額外文字：
{
  "suggestedTitle": "吸引人的拍賣標題",
  "suggestedDescription": "詳細吸引買家的描述文字...",
  "suggestedStartPrice": 建議起始價 (數字),
  "suggestedBuyoutPrice": 建議買斷價 (數字或 null),
  "suggestedCategory": "Electronics",   // 必須是以下其中一個：Electronics, Fashion, Vehicles, Collectibles, Home & Garden, Sports, Books, Art, Other
  "priceRange": "HKD X,XXX - Y,YYY",
  "reason": "估價理由（用中文）",
  "confidence": "high/medium/low",
  "referenceSources": ["參考來源1", "參考來源2"]
}
''';

      List<dynamic> contentList = [{"type": "text", "text": prompt}];

      if (imageBytes != null) {
        final base64Image = base64Encode(imageBytes);
        contentList.add({
          "type": "image_url",
          "image_url": {"url": "data:image/jpeg;base64,$base64Image"}
        });
      }

      final response = await http.post(
        Uri.parse('https://api.x.ai/v1/chat/completions'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $_apiKey'},
        body: jsonEncode({
          "model": _model,
          "messages": [{"role": "user", "content": contentList}],
          "temperature": 0.3,
          "max_tokens": 700,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String content = data['choices'][0]['message']['content'] as String;

        final jsonStart = content.indexOf('{');
        final jsonEnd = content.lastIndexOf('}') + 1;

        if (jsonStart != -1 && jsonEnd > jsonStart) {
          final jsonStr = content.substring(jsonStart, jsonEnd);
          final result = jsonDecode(jsonStr);

          print('✅ AI 完整估價完成（含 suggestedCategory）');

          return {
            'suggestedTitle': result['suggestedTitle']?.toString() ?? 'Premium Item',
            'suggestedDescription': result['suggestedDescription']?.toString() ?? 'Excellent condition item.',
            'suggestedStartPrice': (result['suggestedStartPrice'] as num?)?.toDouble() ?? 1000,
            'suggestedBuyoutPrice': (result['suggestedBuyoutPrice'] as num?)?.toDouble(),
            'suggestedCategory': result['suggestedCategory']?.toString() ?? 'Other',
            'priceRange': result['priceRange']?.toString() ?? 'HKD 500 - 100,000+',
            'reason': result['reason']?.toString() ?? 'Based on market analysis',
            'confidence': result['confidence']?.toString() ?? 'medium',
            'referenceSources': result['referenceSources'] ?? [],
          };
        }
      }
    } catch (e) {
      print('AI 估價異常: $e');
    }

    // 保底值
    return {
      'suggestedTitle': 'Premium Item',
      'suggestedDescription': 'Excellent condition item.',
      'suggestedStartPrice': 1000,
      'suggestedBuyoutPrice': null,
      'priceRange': 'HKD 500 - 100,000+',
      'reason': 'AI 暫時無法精準估價，請參考香港二手市場實際成交價自行調整',
      'confidence': 'low',
      'referenceSources': [
        'https://www.carousell.com.hk/',
        'https://www.facebook.com/marketplace/',
        'https://shop.pegasus.hk/',
        'https://www.faroll.com/',
        'https://www.terminalhk.com/'
      ],
    };
  }

  Future<String> analyzeImageDescription(Uint8List imageBytes) async {
    try {
      final base64Image = base64Encode(imageBytes);

      final response = await http.post(
        Uri.parse('https://api.x.ai/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          "model": _model,
          "messages": [
            {
              "role": "user",
              "content": [
                {
                  "type": "text",
                  "text": "Please describe this image in detail for visual similarity search in a second-hand auction platform. Focus on: main object, brand, model, color, style, material, condition, and any distinctive features. Output in clear, concise English, maximum 80 words."
                },
                {
                  "type": "image_url",
                  "image_url": {"url": "data:image/jpeg;base64,$base64Image"}
                }
              ]
            }
          ],
          "temperature": 0.3,
          "max_tokens": 200,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final desc = data['choices'][0]['message']['content'] as String;
        final displayDesc = desc.length > 100 ? desc.substring(0, 100) + '...' : desc;
        print('AI 圖片描述完成: $displayDesc');
        return desc.trim();
      }
    } catch (e) {
      print('AI 圖片描述失敗: $e');
    }
    return "Unable to analyze image";
  }

  double calculateSimilarity(String desc1, String desc2) {
    if (desc1.isEmpty || desc2.isEmpty) return 0.0;

    final words1 = desc1.toLowerCase().split(RegExp(r'[\s,，.]+'));
    final words2 = desc2.toLowerCase().split(RegExp(r'[\s,，.]+'));

    final set1 = Set<String>.from(words1.where((w) => w.length > 2));
    final set2 = Set<String>.from(words2.where((w) => w.length > 2));

    if (set1.isEmpty || set2.isEmpty) return 0.0;

    final intersection = set1.intersection(set2).length;
    final union = set1.union(set2).length;

    return intersection / union;
  }
}