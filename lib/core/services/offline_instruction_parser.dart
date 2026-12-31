import 'dart:convert';

/// Parsed structured intent produced when running offline without an active LLM weights file
/// or as a fast deterministic pre-processor for rural commands.
class OfflineInstructionIntent {
  final String toolName;
  final Map<String, dynamic> args;
  final String summaryLabel;

  const OfflineInstructionIntent({
    required this.toolName,
    required this.args,
    required this.summaryLabel,
  });
}

/// Deterministic zero-dependency instruction parser for offline agricultural,
/// ledger, inventory, and first-aid commands.
class OfflineInstructionParser {
  static const List<String> _knownCrops = [
    'wheat',
    'rice',
    'paddy',
    'maize',
    'corn',
    'cotton',
    'mustard',
    'potato',
    'tomato',
    'sugarcane',
    'soybean',
    'chickpea',
  ];

  static const List<String> _knownCropTopics = [
    'fertilizer',
    'pest',
    'disease',
    'rust',
    'borer',
    'irrigation',
    'water',
    'soil',
    'seed',
  ];

  /// Attempts to classify a natural-language user instruction into an executable tool call.
  static OfflineInstructionIntent? parse(String rawInput, {String role = 'general'}) {
    final text = rawInput.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();

    // 1. Ledger Summary queries
    if (_matchesAny(lower, ['summary', 'balance', 'cash flow', 'cashflow', 'profit', 'how much money', 'ledger report'])) {
      return const OfflineInstructionIntent(
        toolName: 'localbook_get_summary',
        args: {},
        summaryLabel: 'Calculating offline cash flow summary',
      );
    }

    // 2. Inventory inspection queries
    if (_matchesAny(lower, ['check stock', 'check inventory', 'inventory level', 'remaining stock', 'list stock', 'show stock', 'available stock'])) {
      return const OfflineInstructionIntent(
        toolName: 'salesbuddy_get_inventory',
        args: {},
        summaryLabel: 'Checking offline inventory',
      );
    }

    // 3. Log retail sale: e.g. "sold 5 bags of rice at 850"
    if (_matchesAny(lower, ['sold ', 'log sale', 'log a sale', 'record sale'])) {
      final qtyMatch = RegExp(r'\b(\d+)\b').firstMatch(lower);
      final quantity = qtyMatch != null ? int.tryParse(qtyMatch.group(1)!) ?? 1 : 1;

      final priceMatch = RegExp(r'(?:at|for|@|rs\.?|inr|rupees?)\s*(\d+(?:\.\d+)?)').firstMatch(lower);
      final price = priceMatch != null ? double.tryParse(priceMatch.group(1)!) : null;

      final item = _extractKnownInventoryOrNoun(lower) ?? 'rice bag';
      return OfflineInstructionIntent(
        toolName: 'salesbuddy_log_sale',
        args: {
          'item_name': item,
          'quantity': quantity,
          if (price != null && price != quantity.toDouble()) 'price': price,
        },
        summaryLabel: 'Logging offline sale ($quantity × $item)',
      );
    }

    // 4. Add/update inventory stock
    if (_matchesAny(lower, ['add stock', 'update stock', 'restock', 'new stock', 'add inventory'])) {
      final qtyMatch = RegExp(r'\b(\d+)\b').firstMatch(lower);
      final quantity = qtyMatch != null ? int.tryParse(qtyMatch.group(1)!) ?? 10 : 10;
      final item = _extractKnownInventoryOrNoun(lower) ?? 'organic fertilizer';
      return OfflineInstructionIntent(
        toolName: 'salesbuddy_update_inventory',
        args: {
          'item_name': item,
          'stock_quantity': quantity,
        },
        summaryLabel: 'Updating offline stock (+$quantity $item)',
      );
    }

    // 5. Financial transaction logging: e.g. "add expense 1200 for irrigation"
    if (_matchesAny(lower, ['expense', 'spent', 'paid', 'income', 'earned', 'received', 'transaction', 'rupees', 'rs '])) {
      final amountMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(lower);
      if (amountMatch != null) {
        final amount = double.tryParse(amountMatch.group(1)!) ?? 0;
        if (amount > 0) {
          final isIncome = _matchesAny(lower, ['income', 'earned', 'received', 'sold harvest', 'milk sale']);
          final category = _inferLedgerCategory(lower, isIncome);
          return OfflineInstructionIntent(
            toolName: 'localbook_add_transaction',
            args: {
              'amount': amount,
              'type': isIncome ? 'income' : 'expense',
              'category': category,
              'notes': text,
            },
            summaryLabel: 'Recording offline ${isIncome ? "income" : "expense"} (₹${amount.toStringAsFixed(0)})',
          );
        }
      }
    }

    // 6. Agriculture / KrishiBot advice
    final detectedCrop = _knownCrops.firstWhere(
      (c) => lower.contains(c),
      orElse: () => '',
    );
    final detectedTopic = _knownCropTopics.firstWhere(
      (t) => lower.contains(t),
      orElse: () => '',
    );
    if (detectedCrop.isNotEmpty || detectedTopic.isNotEmpty || role == 'krishibot') {
      final normalizedCrop = detectedCrop == 'paddy' ? 'rice' : (detectedCrop == 'corn' ? 'maize' : detectedCrop);
      String normalizedTopic = detectedTopic;
      if (detectedTopic == 'rust' || detectedTopic == 'borer' || detectedTopic == 'disease') {
        normalizedTopic = 'pest';
      } else if (detectedTopic == 'water') {
        normalizedTopic = 'irrigation';
      }
      return OfflineInstructionIntent(
        toolName: 'krishibot_get_advice',
        args: {
          'crop_name': normalizedCrop,
          'topic': normalizedTopic,
        },
        summaryLabel: 'Looking up offline KrishiBot advisory',
      );
    }

    // 7. Medical first aid
    if (role == 'medguide' || _matchesAny(lower, ['burn', 'cut', 'wound', 'bleed', 'heat stroke', 'dehydration', 'first aid', 'pesticide splash'])) {
      return OfflineInstructionIntent(
        toolName: 'medguide_get_first_aid',
        args: {'symptoms': text},
        summaryLabel: 'Fetching offline MedGuide first-aid steps',
      );
    }

    // 8. Education QA
    if (role == 'tutorbot' || _matchesAny(lower, ['photosynthesis', 'water cycle', 'quadratic', 'explain '])) {
      return OfflineInstructionIntent(
        toolName: 'tutorbot_get_explanation',
        args: {'subject': '', 'topic': text},
        summaryLabel: 'Querying offline TutorBot knowledge base',
      );
    }

    return null;
  }

  /// Formats raw JSON output from an offline tool execution into readable Markdown.
  static String formatToolResultMarkdown(
    OfflineInstructionIntent intent,
    String resultJson, {
    required bool hasLocalModelLoaded,
  }) {
    final decoded = jsonDecode(resultJson);
    final footer = hasLocalModelLoaded
        ? '\n\n*Processed offline via local SQLite store.*'
        : '\n\n> 💡 *Offline Rule Engine + SQLite active. Download a Small LM (GGUF) in **AI Settings** for open-ended offline conversations.*';

    if (decoded is Map && decoded.containsKey('error')) {
      return '⚠️ **Offline Action Notice:** ${decoded['error']}$footer';
    }

    switch (intent.toolName) {
      case 'localbook_get_summary':
        if (decoded is Map) {
          final inc = decoded['total_income'] ?? 0;
          final exp = decoded['total_expense'] ?? 0;
          final net = decoded['net_balance'] ?? 0;
          final count = decoded['count'] ?? 0;
          return '''
📊 **Offline Cash Flow Summary**

| Metric | Value |
| :--- | :--- |
| Total Income | **₹$inc** |
| Total Expense | **₹$exp** |
| Net Balance | **₹$net** |
| Recorded Entries | **$count** |
$footer''';
        }
        break;

      case 'localbook_add_transaction':
        if (decoded is Map) {
          final data = decoded['data'] as Map? ?? {};
          return '✅ **Transaction Saved Offline**\n\n- **Type:** ${data['type']}\n- **Amount:** **₹${data['amount']}**\n- **Category:** ${data['category']}\n- **Sync Status:** Queued for Supabase sync$footer';
        }
        break;

      case 'salesbuddy_get_inventory':
        if (decoded is List) {
          final buf = StringBuffer('📦 **Offline Inventory Stock**\n\n| Item | Stock | Price/Unit |\n| :--- | :--- | :--- |\n');
          for (final item in decoded) {
            if (item is Map) {
              buf.writeln('| ${item['item_name']} | **${item['stock_quantity']}** | ₹${item['price_per_unit']} |');
            }
          }
          buf.write(footer);
          return buf.toString();
        }
        break;

      case 'salesbuddy_log_sale':
        if (decoded is Map) {
          final data = decoded['data'] as Map? ?? {};
          return '💰 **Sale Logged Offline**\n\n- **Item:** ${data['item_name']}\n- **Quantity Sold:** **${data['quantity_sold']}**\n- **Total Amount:** **₹${data['total_amount']}**\n- **Sync Status:** Queued for Supabase sync$footer';
        }
        break;

      case 'salesbuddy_update_inventory':
        if (decoded is Map) {
          final data = decoded['data'] as Map? ?? {};
          return '📦 **Inventory Updated Offline**\n\n- **Item:** ${data['item_name']}\n- **New Stock:** **${data['stock_quantity']}**\n- **Unit Price:** ₹${data['price_per_unit']}$footer';
        }
        break;

      case 'krishibot_get_advice':
        if (decoded is List && decoded.isNotEmpty) {
          final buf = StringBuffer('🌾 **KrishiBot Offline Crop Advisory**\n\n');
          for (final row in decoded) {
            if (row is Map) {
              buf.writeln('### ${row['crop_name'].toString().toUpperCase()} — ${row['topic']} (${row['recommended_season'] ?? 'General'})');
              buf.writeln('${row['content']}\n');
            }
          }
          buf.write(footer);
          return buf.toString();
        }
        break;

      case 'medguide_get_first_aid':
        if (decoded is List && decoded.isNotEmpty) {
          final buf = StringBuffer('🩺 **MedGuide Offline First-Aid**\n\n');
          for (final row in decoded) {
            if (row is Map) {
              buf.writeln('### ${row['title']}');
              buf.writeln('${row['first_aid']}\n');
            }
          }
          buf.writeln('⚠️ *Seek professional care at the nearest primary health center for severe cases.*');
          buf.write(footer);
          return buf.toString();
        }
        break;

      case 'tutorbot_get_explanation':
        if (decoded is List && decoded.isNotEmpty) {
          final buf = StringBuffer('📚 **TutorBot Offline Knowledge**\n\n');
          for (final row in decoded) {
            if (row is Map) {
              buf.writeln('**${row['question']}**\n${row['answer']}\n');
            }
          }
          buf.write(footer);
          return buf.toString();
        }
        break;
    }

    return '✅ **Offline Tool Output**\n\n```json\n${const JsonEncoder.withIndent('  ').convert(decoded)}\n```$footer';
  }

  static bool _matchesAny(String haystack, List<String> needles) {
    return needles.any(haystack.contains);
  }

  static String? _extractKnownInventoryOrNoun(String lower) {
    const knownItems = [
      'rice bag',
      'wheat bag',
      'organic fertilizer',
      'pesticide spray',
      'hybrid seeds packet',
      'rice',
      'wheat',
      'fertilizer',
      'urea',
      'pesticide',
      'seeds',
    ];
    for (final item in knownItems) {
      if (lower.contains(item)) return item;
    }
    return null;
  }

  static String _inferLedgerCategory(String lower, bool isIncome) {
    if (lower.contains('irrigat') || lower.contains('water') || lower.contains('pump')) return 'irrigation';
    if (lower.contains('seed')) return 'seeds purchase';
    if (lower.contains('fertiliz') || lower.contains('urea')) return 'fertilizer';
    if (lower.contains('pesticid') || lower.contains('spray')) return 'pesticide';
    if (lower.contains('diesel') || lower.contains('tractor') || lower.contains('fuel')) return 'fuel & machinery';
    if (lower.contains('milk') || lower.contains('dairy')) return 'dairy sales';
    if (isIncome) return 'crop sale';
    return 'farm operations';
  }
}
