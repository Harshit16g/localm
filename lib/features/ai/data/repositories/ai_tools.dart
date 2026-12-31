import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/local_db/local_database.dart';

/// Executes structured tools for LocaLLM's 6 core modules (`KrishiBot`, `LocalBook`,
/// `SalesBuddy`, `MedGuide`, `TutorBot`, `LangBridge`).
///
/// Uses a dual persistence pipeline:
/// - Writes/reads SQLite (`LocalDatabase`) so every command works seamlessly offline.
/// - Syncs with Supabase when connectivity is available; queues offline writes as `pending`.
class AiTools {
  final SupabaseClient _client;
  final LocalDatabase _localDb;

  AiTools({
    SupabaseClient? client,
    LocalDatabase? localDb,
  })  : _client = client ?? Supabase.instance.client,
        _localDb = localDb ?? LocalDatabase.instance;

  /// Canonical tool definitions passed to `llamadart` for native on-device tool calling.
  static List<ToolDefinition> get llamadartDefinitions => [
        ToolDefinition(
          name: 'localbook_add_transaction',
          description: 'Record a farm or business income/expense financial transaction.',
          parameters: [
            ToolParam.number('amount', description: 'Transaction amount in INR', required: true),
            ToolParam.enumType('type', values: ['income', 'expense'], required: true),
            ToolParam.string('category', description: 'Category such as seeds, irrigation, crop sale', required: true),
            ToolParam.string('notes', description: 'Short transaction notes'),
          ],
        ),
        const ToolDefinition(
          name: 'localbook_get_summary',
          description: 'Calculate total income, total expense, and net cash flow balance.',
          parameters: [],
        ),
        ToolDefinition(
          name: 'krishibot_get_advice',
          description: 'Retrieve farming advisory on crop diseases, pests, fertilizers, or irrigation.',
          parameters: [
            ToolParam.string('crop_name', description: 'Crop name like wheat, rice, cotton, maize'),
            ToolParam.string('topic', description: 'Topic like pest, fertilizer, irrigation, soil'),
          ],
        ),
        ToolDefinition(
          name: 'medguide_get_first_aid',
          description: 'Retrieve first-aid steps for burns, cuts, heat stroke, or pesticide exposure.',
          parameters: [
            ToolParam.string('symptoms', description: 'Observed symptoms or injury type', required: true),
          ],
        ),
        ToolDefinition(
          name: 'tutorbot_get_explanation',
          description: 'Look up concise academic explanations for science or math topics.',
          parameters: [
            ToolParam.string('subject', description: 'Subject like science or mathematics'),
            ToolParam.string('topic', description: 'Topic keyword', required: true),
          ],
        ),
        ToolDefinition(
          name: 'salesbuddy_log_sale',
          description: 'Log a retail sale and decrement inventory stock.',
          parameters: [
            ToolParam.string('item_name', description: 'Product name', required: true),
            ToolParam.integer('quantity', description: 'Units sold', required: true),
            ToolParam.number('price', description: 'Optional unit price override'),
          ],
        ),
        const ToolDefinition(
          name: 'salesbuddy_get_inventory',
          description: 'Fetch current inventory items and remaining stock counts.',
          parameters: [],
        ),
        ToolDefinition(
          name: 'salesbuddy_update_inventory',
          description: 'Add stock or create a new inventory item.',
          parameters: [
            ToolParam.string('item_name', description: 'Product name', required: true),
            ToolParam.integer('stock_quantity', description: 'Stock quantity delta to add', required: true),
            ToolParam.number('price_per_unit', description: 'Price per unit'),
            ToolParam.string('unit', description: 'Unit label such as bags or bottles'),
          ],
        ),
      ];

  Future<String> executeTool(
    String toolName,
    Map<String, dynamic> args, {
    bool preferOffline = false,
  }) async {
    debugPrint('[LocaLLM/AiTools] Executing $toolName (preferOffline=$preferOffline) args=$args');
    try {
      switch (toolName) {
        case 'localbook_add_transaction':
          return await _localbookAddTransaction(args, preferOffline: preferOffline);
        case 'localbook_get_summary':
          return await _localbookGetSummary(preferOffline: preferOffline);
        case 'krishibot_get_advice':
          return await _krishibotGetAdvice(args, preferOffline: preferOffline);
        case 'medguide_get_first_aid':
          return await _medguideGetFirstAid(args, preferOffline: preferOffline);
        case 'tutorbot_get_explanation':
          return await _tutorbotGetExplanation(args, preferOffline: preferOffline);
        case 'langbridge_translate':
          return await _langbridgeTranslate(args);
        case 'salesbuddy_log_sale':
          return await _salesbuddyLogSale(args, preferOffline: preferOffline);
        case 'salesbuddy_get_inventory':
          return await _salesbuddyGetInventory(preferOffline: preferOffline);
        case 'salesbuddy_update_inventory':
          return await _salesbuddyUpdateInventory(args, preferOffline: preferOffline);
        default:
          return jsonEncode({'error': 'Tool "$toolName" is not implemented.'});
      }
    } catch (e) {
      debugPrint('[LocaLLM/AiTools] Tool execution exception: $e');
      return jsonEncode({'error': 'Execution failed: $e'});
    }
  }

  Future<String> _localbookAddTransaction(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final amount = double.tryParse(args['amount']?.toString() ?? '0') ?? 0.0;
    final type = args['type']?.toString().toLowerCase() == 'income' ? 'income' : 'expense';
    final category = (args['category']?.toString().trim().isNotEmpty ?? false)
        ? args['category'].toString().trim()
        : 'other';
    final notes = args['notes']?.toString() ?? '';

    if (amount <= 0) {
      return jsonEncode({'error': 'Amount must be positive and non-zero.'});
    }

    if (!preferOffline) {
      try {
        final userId = _client.auth.currentUser?.id;
        final response = await _client
            .from('localbook_transactions')
            .insert({
              if (userId != null) 'user_id': userId,
              'amount': amount,
              'type': type,
              'category': category,
              'notes': notes,
            })
            .select()
            .single()
            .timeout(const Duration(seconds: 6));

        await _localDb.insertTransaction(
          amount: amount,
          type: type,
          category: category,
          notes: notes,
          syncStatus: 'synced',
        );

        return jsonEncode({
          'success': true,
          'message': 'Transaction logged to Supabase and cached in local SQLite.',
          'data': response,
        });
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase localbook insert failed, persisting offline: $e');
      }
    }

    final saved = await _localDb.insertTransaction(
      amount: amount,
      type: type,
      category: category,
      notes: notes,
      syncStatus: 'pending',
    );
    return jsonEncode({
      'success': true,
      'message': 'Saved to offline SQLite ledger (queued for Supabase sync).',
      'data': saved,
    });
  }

  Future<String> _localbookGetSummary({required bool preferOffline}) async {
    if (!preferOffline) {
      try {
        final response = await _client
            .from('localbook_transactions')
            .select()
            .timeout(const Duration(seconds: 6));
        final List transactions = response as List;
        double income = 0.0;
        double expense = 0.0;
        for (final t in transactions) {
          final amt = double.tryParse(t['amount']?.toString() ?? '0') ?? 0.0;
          if (t['type'] == 'income') {
            income += amt;
          } else {
            expense += amt;
          }
        }
        return jsonEncode({
          'total_income': income,
          'total_expense': expense,
          'net_balance': income - expense,
          'count': transactions.length,
          'source': 'supabase_cloud',
        });
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase summary fallback to SQLite: $e');
      }
    }

    final summary = await _localDb.getLedgerSummary();
    return jsonEncode(summary);
  }

  Future<String> _krishibotGetAdvice(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final crop = args['crop_name']?.toString().toLowerCase().trim() ?? '';
    final topic = args['topic']?.toString().toLowerCase().trim() ?? '';

    if (!preferOffline) {
      try {
        var query = _client.from('krishibot_advice').select();
        if (crop.isNotEmpty) query = query.ilike('crop_name', '%$crop%');
        if (topic.isNotEmpty) query = query.ilike('topic', '%$topic%');
        final results = await query.timeout(const Duration(seconds: 6)) as List;
        if (results.isNotEmpty) return jsonEncode(results);
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase krishibot fallback to SQLite: $e');
      }
    }

    var local = await _localDb.queryCropAdvice(cropName: crop, topic: topic);
    if (local.isEmpty && crop.isNotEmpty) {
      local = await _localDb.queryCropAdvice(cropName: crop);
    }
    if (local.isEmpty) {
      local = await _localDb.queryCropAdvice();
    }
    return jsonEncode(local);
  }

  Future<String> _medguideGetFirstAid(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final symptoms = args['symptoms']?.toString().toLowerCase().trim() ?? '';

    if (!preferOffline) {
      try {
        final conditions = await _client
            .from('medguide_conditions')
            .select()
            .timeout(const Duration(seconds: 6)) as List;
        final matched = conditions.where((element) {
          final symStr = element['symptoms']?.toString().toLowerCase() ?? '';
          return symptoms.split(RegExp(r'[\s,]+')).any((w) => w.length >= 3 && symStr.contains(w));
        }).toList();
        if (matched.isNotEmpty) return jsonEncode(matched);
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase medguide fallback to SQLite: $e');
      }
    }

    final local = await _localDb.queryFirstAid(symptoms);
    if (local.isEmpty) {
      return jsonEncode({
        'message':
            'No exact first-aid match found locally. Clean any wound with water, rest in shade, and visit the nearest primary health center.',
      });
    }
    return jsonEncode(local);
  }

  Future<String> _tutorbotGetExplanation(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final subject = args['subject']?.toString().toLowerCase().trim() ?? '';
    final topic = args['topic']?.toString().toLowerCase().trim() ?? '';

    if (!preferOffline) {
      try {
        var query = _client.from('tutorbot_qa').select();
        if (subject.isNotEmpty) query = query.ilike('subject', '%$subject%');
        if (topic.isNotEmpty) query = query.ilike('topic', '%$topic%');
        final results = await query.timeout(const Duration(seconds: 6)) as List;
        if (results.isNotEmpty) return jsonEncode(results);
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase tutorbot fallback to SQLite: $e');
      }
    }

    final local = await _localDb.queryTutorQa(subject: subject, topic: topic);
    if (local.isEmpty) {
      return jsonEncode({
        'message': 'No matching study note found locally for "$topic".',
      });
    }
    return jsonEncode(local);
  }

  Future<String> _langbridgeTranslate(Map<String, dynamic> args) async {
    final text = args['text']?.toString() ?? '';
    final targetLang = args['target_lang']?.toString() ?? 'Hindi';
    return jsonEncode({
      'instruction': 'Translate the text accurately into $targetLang.',
      'original_text': text,
      'target_language': targetLang,
    });
  }

  Future<String> _salesbuddyLogSale(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final itemName = args['item_name']?.toString().trim() ?? '';
    final quantity = int.tryParse(args['quantity']?.toString() ?? '1') ?? 1;
    final priceOverride = double.tryParse(args['price']?.toString() ?? '0') ?? 0.0;

    if (itemName.isEmpty || quantity <= 0) {
      return jsonEncode({'error': 'Item name and positive quantity are required.'});
    }

    if (!preferOffline) {
      try {
        final inventoryRecords = await _client
            .from('salesbuddy_inventory')
            .select()
            .ilike('item_name', '%$itemName%')
            .timeout(const Duration(seconds: 6)) as List;

        double unitPrice = priceOverride > 0 ? priceOverride : 500.0;
        String matchedName = itemName;

        if (inventoryRecords.isNotEmpty) {
          final item = inventoryRecords[0];
          matchedName = item['item_name'];
          if (priceOverride <= 0) {
            unitPrice = double.tryParse(item['price_per_unit']?.toString() ?? '500') ?? 500.0;
          }
          final currentStock = int.tryParse(item['stock_quantity']?.toString() ?? '0') ?? 0;
          await _client
              .from('salesbuddy_inventory')
              .update({'stock_quantity': currentStock - quantity})
              .eq('id', item['id'])
              .timeout(const Duration(seconds: 6));
        }

        final totalAmount = quantity * unitPrice;
        final userId = _client.auth.currentUser?.id;
        final saleResp = await _client
            .from('salesbuddy_sales')
            .insert({
              if (userId != null) 'user_id': userId,
              'item_name': matchedName,
              'quantity_sold': quantity,
              'total_amount': totalAmount,
            })
            .select()
            .single()
            .timeout(const Duration(seconds: 6));

        await _localDb.logSale(
          itemName: matchedName,
          quantity: quantity,
          priceOverride: unitPrice,
          syncStatus: 'synced',
        );

        return jsonEncode({
          'success': true,
          'message': 'Sale logged and stock updated in Supabase + SQLite.',
          'data': saleResp,
        });
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase sale log fallback to SQLite: $e');
      }
    }

    final saved = await _localDb.logSale(
      itemName: itemName,
      quantity: quantity,
      priceOverride: priceOverride,
      syncStatus: 'pending',
    );
    return jsonEncode({
      'success': true,
      'message': 'Sale recorded in offline SQLite (queued for Supabase sync).',
      'data': saved,
    });
  }

  Future<String> _salesbuddyGetInventory({required bool preferOffline}) async {
    if (!preferOffline) {
      try {
        final response = await _client
            .from('salesbuddy_inventory')
            .select()
            .timeout(const Duration(seconds: 6)) as List;
        if (response.isNotEmpty) return jsonEncode(response);
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase inventory fallback to SQLite: $e');
      }
    }
    final local = await _localDb.getInventory();
    return jsonEncode(local);
  }

  Future<String> _salesbuddyUpdateInventory(
    Map<String, dynamic> args, {
    required bool preferOffline,
  }) async {
    final itemName = args['item_name']?.toString().trim() ?? '';
    final quantity = int.tryParse(args['stock_quantity']?.toString() ?? '0') ?? 0;
    final price = double.tryParse(args['price_per_unit']?.toString() ?? '0') ?? 0.0;
    final unit = args['unit']?.toString() ?? 'bags';

    if (itemName.isEmpty) {
      return jsonEncode({'error': 'Item name cannot be empty.'});
    }

    if (!preferOffline) {
      try {
        final existingList = await _client
            .from('salesbuddy_inventory')
            .select()
            .ilike('item_name', itemName)
            .timeout(const Duration(seconds: 6)) as List;

        if (existingList.isNotEmpty) {
          final existing = existingList[0];
          final currentStock = int.tryParse(existing['stock_quantity']?.toString() ?? '0') ?? 0;
          final updateData = <String, dynamic>{'stock_quantity': currentStock + quantity};
          if (price > 0) updateData['price_per_unit'] = price;

          final updated = await _client
              .from('salesbuddy_inventory')
              .update(updateData)
              .eq('id', existing['id'])
              .select()
              .single()
              .timeout(const Duration(seconds: 6));

          await _localDb.upsertInventory(
            itemName: itemName,
            quantityDelta: quantity,
            pricePerUnit: price,
            unit: unit,
            syncStatus: 'synced',
          );
          return jsonEncode({'success': true, 'data': updated});
        } else {
          final userId = _client.auth.currentUser?.id;
          final inserted = await _client
              .from('salesbuddy_inventory')
              .insert({
                if (userId != null) 'user_id': userId,
                'item_name': itemName,
                'stock_quantity': quantity,
                'price_per_unit': price > 0 ? price : 500.0,
              })
              .select()
              .single()
              .timeout(const Duration(seconds: 6));

          await _localDb.upsertInventory(
            itemName: itemName,
            quantityDelta: quantity,
            pricePerUnit: price,
            unit: unit,
            syncStatus: 'synced',
          );
          return jsonEncode({'success': true, 'data': inserted});
        }
      } catch (e) {
        debugPrint('[LocaLLM/AiTools] Supabase inventory update fallback to SQLite: $e');
      }
    }

    final saved = await _localDb.upsertInventory(
      itemName: itemName,
      quantityDelta: quantity,
      pricePerUnit: price,
      unit: unit,
      syncStatus: 'pending',
    );
    return jsonEncode({
      'success': true,
      'message': 'Inventory updated in offline SQLite (queued for Supabase sync).',
      'data': saved,
    });
  }
}
