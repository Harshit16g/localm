import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persistent local SQLite database powering LocaLLM's offline-first modules.
/// Stores agricultural advisories, local ledger transactions, retail inventory,
/// sales records, first-aid guides, and educational Q&A, plus pending sync state.
class LocalDatabase {
  static const String _dbName = 'localm_offline_v1.db';
  static const int _dbVersion = 1;

  LocalDatabase._internal();
  static final LocalDatabase instance = LocalDatabase._internal();

  Database? _db;
  Completer<Database>? _initCompleter;

  Future<Database> get database async {
    if (_db != null) return _db!;
    if (_initCompleter != null) return _initCompleter!.future;

    _initCompleter = Completer<Database>();
    try {
      final dbPath = await getDatabasesPath();
      final fullPath = p.join(dbPath, _dbName);
      final db = await openDatabase(
        fullPath,
        version: _dbVersion,
        onConfigure: (db) async {
          // WAL mode dramatically improves concurrent read/write latency on flash storage.
          await db.rawQuery('PRAGMA journal_mode = WAL');
          await db.execute('PRAGMA synchronous = NORMAL');
        },
        onCreate: _onCreate,
      );
      _db = db;
      _initCompleter!.complete(db);
      return db;
    } catch (e) {
      _initCompleter!.completeError(e);
      _initCompleter = null;
      rethrow;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE localbook_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE krishibot_advice (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        crop_name TEXT NOT NULL,
        topic TEXT NOT NULL,
        content TEXT NOT NULL,
        recommended_season TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE medguide_conditions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        symptoms TEXT NOT NULL,
        title TEXT NOT NULL,
        first_aid TEXT NOT NULL,
        description TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE tutorbot_qa (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        topic TEXT NOT NULL,
        question TEXT NOT NULL,
        answer TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE salesbuddy_inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT UNIQUE NOT NULL,
        stock_quantity INTEGER NOT NULL DEFAULT 0,
        price_per_unit REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT 'bags',
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'synced'
      )
    ''');

    await db.execute('''
      CREATE TABLE salesbuddy_sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT NOT NULL,
        quantity_sold INTEGER NOT NULL,
        total_amount REAL NOT NULL,
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    // Targeted indexes eliminate full table scans on offline lookups and sync polling.
    await db.execute('CREATE INDEX idx_tx_sync_status ON localbook_transactions(sync_status)');
    await db.execute('CREATE INDEX idx_inv_sync_status ON salesbuddy_inventory(sync_status)');
    await db.execute('CREATE INDEX idx_sales_sync_status ON salesbuddy_sales(sync_status)');
    await db.execute('CREATE INDEX idx_krishi_crop_topic ON krishibot_advice(crop_name, topic)');
    await db.execute('CREATE INDEX idx_tutor_subject_topic ON tutorbot_qa(subject, topic)');

    await _seedInitialData(db);
  }

  Future<void> _seedInitialData(Database db) async {
    final batch = db.batch();
    final now = DateTime.now().toUtc().toIso8601String();

    const cropAdvice = [
      {
        'crop_name': 'wheat',
        'topic': 'fertilizer',
        'content':
            'Apply Urea (120 kg/ha) and Single Super Phosphate (SSP, 50 kg/ha). Apply basal dose at sowing and top-dress at crown root initiation (21 days).',
        'recommended_season': 'Rabi',
      },
      {
        'crop_name': 'wheat',
        'topic': 'pest',
        'content':
            'For Yellow Rust / Stripe Rust, spray Propiconazole 25 EC @ 0.1% (1 ml/L water) or Tebuconazole 250 EC @ 0.05% immediately upon spotting yellow pustules.',
        'recommended_season': 'Rabi',
      },
      {
        'crop_name': 'wheat',
        'topic': 'irrigation',
        'content':
            'Wheat needs 5–6 critical irrigations: Crown Root Initiation (21 DAS), Tillering (40 DAS), Late Jointing (60 DAS), Flowering (80 DAS), and Milking (100 DAS).',
        'recommended_season': 'Rabi',
      },
      {
        'crop_name': 'rice',
        'topic': 'irrigation',
        'content':
            'Maintain 2–5 cm standing water from tillering through grain elongation. Drain field completely 10 days before harvest.',
        'recommended_season': 'Kharif',
      },
      {
        'crop_name': 'rice',
        'topic': 'soil',
        'content':
            'Best grown in clay or clayey-loam soils capable of holding water with optimal soil pH between 5.5 and 6.5.',
        'recommended_season': 'Kharif',
      },
      {
        'crop_name': 'rice',
        'topic': 'pest',
        'content':
            'For Stem Borer, apply Cartap Hydrochloride 4G @ 25 kg/ha or spray Chlorantraniliprole 18.5 SC @ 150 ml/ha.',
        'recommended_season': 'Kharif',
      },
      {
        'crop_name': 'maize',
        'topic': 'fertilizer',
        'content':
            'Apply N:P:K at 120:60:40 kg/ha. Mix full P & K at sowing and split Nitrogen into three doses (basal, knee-high, tasseling).',
        'recommended_season': 'Kharif',
      },
      {
        'crop_name': 'cotton',
        'topic': 'pest',
        'content':
            'For Pink Bollworm, install 5 pheromone traps/ha and spray Neem oil (1% EC) or Emamectin Benzoate 5 SG @ 250 g/ha.',
        'recommended_season': 'Kharif',
      },
      {
        'crop_name': 'mustard',
        'topic': 'pest',
        'content':
            'For Mustard Aphid, spray Imidacloprid 17.8 SL @ 0.5 ml/L or Neem Seed Kernel Extract (5%) in late evening to protect pollinators.',
        'recommended_season': 'Rabi',
      },
      {
        'crop_name': 'potato',
        'topic': 'pest',
        'content':
            'To prevent Late Blight in humid fog, spray Mancozeb 75 WP @ 2 g/L prophylactically or Cymoxanil + Mancozeb if lesions appear.',
        'recommended_season': 'Rabi',
      },
      {
        'crop_name': 'tomato',
        'topic': 'pest',
        'content':
            'For Leaf Curl Virus vector (Whitefly), use yellow sticky traps (15/acre) and spray Thiamethoxam 25 WG @ 0.3 g/L.',
        'recommended_season': 'All',
      },
      {
        'crop_name': 'sugarcane',
        'topic': 'irrigation',
        'content':
            'Formative stage (45–120 days) is moisture-critical; irrigate every 10–12 days in summer and apply trash mulching to conserve soil moisture.',
        'recommended_season': 'Annual',
      },
    ];
    for (final row in cropAdvice) {
      batch.insert('krishibot_advice', row);
    }

    const medConditions = [
      {
        'symptoms': 'burn, heat, red skin, scald',
        'title': 'Minor Heat Burns',
        'first_aid':
            '1. Cool under clean running water for 10–20 minutes (never use ice).\n2. Remove tight rings/watches before swelling.\n3. Cover loosely with sterile non-stick cloth; do not pop blisters.',
        'description': 'Superficial first/second-degree thermal skin burns.',
      },
      {
        'symptoms': 'cut, bleeding, wound, scrape',
        'title': 'Cuts and Minor Wounds',
        'first_aid':
            '1. Rinse gently with clean water.\n2. Apply firm direct pressure using a clean cloth to stop bleeding.\n3. Elevate limb if possible and cover with sterile dressing.',
        'description': 'External skin lacerations and farm tool minor cuts.',
      },
      {
        'symptoms': 'dehydration, dizziness, heat stroke, fainting, cramps',
        'title': 'Heat Exhaustion & Dehydration',
        'first_aid':
            '1. Move immediately to shade or cool shelter.\n2. Lie down and slightly elevate legs.\n3. Loosen tight clothing and sip ORS (Oral Rehydration Solution) or clean water.',
        'description': 'High-temperature sun exposure exhaustion common during fieldwork.',
      },
      {
        'symptoms': 'pesticide, chemical, eye splash, poisoning',
        'title': 'Pesticide Splash / Exposure',
        'first_aid':
            '1. Flush eyes/skin immediately with clean running water for at least 15 minutes.\n2. Remove contaminated clothes.\n3. Do NOT induce vomiting; carry the pesticide label to the nearest health clinic immediately.',
        'description': 'Emergency agricultural chemical splash protocol.',
      },
    ];
    for (final row in medConditions) {
      batch.insert('medguide_conditions', row);
    }

    const tutorRows = [
      {
        'subject': 'science',
        'topic': 'photosynthesis',
        'question': 'What is photosynthesis?',
        'answer':
            'Plants convert sunlight, water, and CO2 into glucose and oxygen inside chloroplasts: 6CO2 + 6H2O -> C6H12O6 + 6O2.',
      },
      {
        'subject': 'science',
        'topic': 'water cycle',
        'question': 'Explain the water cycle.',
        'answer':
            'Water moves continuously through Evaporation, Condensation (clouds), Precipitation (rain), and Collection into rivers and groundwater.',
      },
      {
        'subject': 'mathematics',
        'topic': 'quadratics',
        'question': 'What is the quadratic formula?',
        'answer': 'For ax^2 + bx + c = 0, x = (-b ± sqrt(b^2 - 4ac)) / (2a).',
      },
    ];
    for (final row in tutorRows) {
      batch.insert('tutorbot_qa', row);
    }

    const inventoryRows = [
      {'item_name': 'rice bag', 'stock_quantity': 150, 'price_per_unit': 850.0, 'unit': 'bags'},
      {'item_name': 'wheat bag', 'stock_quantity': 120, 'price_per_unit': 720.0, 'unit': 'bags'},
      {'item_name': 'organic fertilizer', 'stock_quantity': 45, 'price_per_unit': 350.0, 'unit': 'bags'},
      {'item_name': 'pesticide spray', 'stock_quantity': 30, 'price_per_unit': 220.0, 'unit': 'bottles'},
      {'item_name': 'hybrid seeds packet', 'stock_quantity': 80, 'price_per_unit': 180.0, 'unit': 'packets'},
    ];
    for (final row in inventoryRows) {
      batch.insert('salesbuddy_inventory', {
        ...row,
        'updated_at': now,
        'sync_status': 'synced',
      });
    }

    final txRows = [
      {
        'amount': 25000.0,
        'type': 'income',
        'category': 'crop sale',
        'notes': 'Sold 30 bags of wheat harvest at mandi',
        'created_at': now,
        'sync_status': 'synced',
      },
      {
        'amount': 4500.0,
        'type': 'expense',
        'category': 'seeds purchase',
        'notes': 'Hybrid cotton seeds for Kharif sowing',
        'created_at': now,
        'sync_status': 'synced',
      },
      {
        'amount': 12000.0,
        'type': 'income',
        'category': 'milk sales',
        'notes': 'Weekly dairy milk collection payout',
        'created_at': now,
        'sync_status': 'synced',
      },
    ];
    for (final row in txRows) {
      batch.insert('localbook_transactions', row);
    }

    await batch.commit(noResult: true);
  }

  // ─── LocalBook Queries ──────────────────────────────────────────────────────

  Future<Map<String, dynamic>> insertTransaction({
    required double amount,
    required String type,
    required String category,
    required String notes,
    String syncStatus = 'pending',
  }) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    final id = await db.insert('localbook_transactions', {
      'amount': amount,
      'type': type,
      'category': category,
      'notes': notes,
      'created_at': now,
      'sync_status': syncStatus,
    });
    return {
      'id': id,
      'amount': amount,
      'type': type,
      'category': category,
      'notes': notes,
      'created_at': now,
      'sync_status': syncStatus,
    };
  }

  Future<List<Map<String, dynamic>>> getTransactions() async {
    final db = await database;
    return db.query('localbook_transactions', orderBy: 'id DESC');
  }

  Future<Map<String, dynamic>> getLedgerSummary() async {
    final rows = await getTransactions();
    double income = 0;
    double expense = 0;
    for (final row in rows) {
      final amt = (row['amount'] as num?)?.toDouble() ?? 0.0;
      if (row['type'] == 'income') {
        income += amt;
      } else {
        expense += amt;
      }
    }
    return {
      'total_income': income,
      'total_expense': expense,
      'net_balance': income - expense,
      'count': rows.length,
      'source': 'sqlite_offline_ledger',
    };
  }

  // ─── KrishiBot Queries ──────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> queryCropAdvice({
    String cropName = '',
    String topic = '',
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (cropName.trim().isNotEmpty) {
      whereClauses.add('LOWER(crop_name) LIKE ?');
      whereArgs.add('%${cropName.trim().toLowerCase()}%');
    }
    if (topic.trim().isNotEmpty) {
      whereClauses.add('LOWER(topic) LIKE ?');
      whereArgs.add('%${topic.trim().toLowerCase()}%');
    }

    return db.query(
      'krishibot_advice',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
    );
  }

  // ─── MedGuide & TutorBot Queries ────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> queryFirstAid(String symptoms) async {
    final db = await database;
    final all = await db.query('medguide_conditions');
    final tokens = symptoms
        .toLowerCase()
        .split(RegExp(r'[\s,]+'))
        .where((w) => w.length >= 3)
        .toList();
    if (tokens.isEmpty) return all;

    return all.where((row) {
      final haystack = '${row['symptoms']} ${row['title']}'.toLowerCase();
      return tokens.any(haystack.contains);
    }).toList();
  }

  Future<List<Map<String, dynamic>>> queryTutorQa({
    String subject = '',
    String topic = '',
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];
    if (subject.trim().isNotEmpty) {
      whereClauses.add('LOWER(subject) LIKE ?');
      whereArgs.add('%${subject.trim().toLowerCase()}%');
    }
    if (topic.trim().isNotEmpty) {
      whereClauses.add('(LOWER(topic) LIKE ? OR LOWER(question) LIKE ?)');
      final pattern = '%${topic.trim().toLowerCase()}%';
      whereArgs.addAll([pattern, pattern]);
    }
    return db.query(
      'tutorbot_qa',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
    );
  }

  // ─── SalesBuddy Queries ─────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getInventory() async {
    final db = await database;
    return db.query('salesbuddy_inventory', orderBy: 'item_name ASC');
  }

  Future<Map<String, dynamic>> upsertInventory({
    required String itemName,
    required int quantityDelta,
    double pricePerUnit = 0.0,
    String unit = 'bags',
    String syncStatus = 'pending',
  }) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await db.query(
      'salesbuddy_inventory',
      where: 'LOWER(item_name) LIKE ?',
      whereArgs: ['%${itemName.trim().toLowerCase()}%'],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final row = existing.first;
      final currentQty = (row['stock_quantity'] as num?)?.toInt() ?? 0;
      final currentPrice = (row['price_per_unit'] as num?)?.toDouble() ?? 500.0;
      final newQty = currentQty + quantityDelta;
      final newPrice = pricePerUnit > 0 ? pricePerUnit : currentPrice;

      await db.update(
        'salesbuddy_inventory',
        {
          'stock_quantity': newQty,
          'price_per_unit': newPrice,
          'updated_at': now,
          'sync_status': syncStatus,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
      return {
        'id': row['id'],
        'item_name': row['item_name'],
        'stock_quantity': newQty,
        'price_per_unit': newPrice,
        'unit': row['unit'],
        'sync_status': syncStatus,
      };
    } else {
      final effectivePrice = pricePerUnit > 0 ? pricePerUnit : 500.0;
      final id = await db.insert('salesbuddy_inventory', {
        'item_name': itemName.trim().toLowerCase(),
        'stock_quantity': quantityDelta,
        'price_per_unit': effectivePrice,
        'unit': unit,
        'updated_at': now,
        'sync_status': syncStatus,
      });
      return {
        'id': id,
        'item_name': itemName.trim().toLowerCase(),
        'stock_quantity': quantityDelta,
        'price_per_unit': effectivePrice,
        'unit': unit,
        'sync_status': syncStatus,
      };
    }
  }

  Future<Map<String, dynamic>> logSale({
    required String itemName,
    required int quantity,
    double priceOverride = 0.0,
    String syncStatus = 'pending',
  }) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    final matches = await db.query(
      'salesbuddy_inventory',
      where: 'LOWER(item_name) LIKE ?',
      whereArgs: ['%${itemName.trim().toLowerCase()}%'],
      limit: 1,
    );

    double unitPrice = priceOverride > 0 ? priceOverride : 500.0;
    String canonicalName = itemName.trim();
    int? remainingStock;

    if (matches.isNotEmpty) {
      final item = matches.first;
      canonicalName = item['item_name']?.toString() ?? canonicalName;
      if (priceOverride <= 0) {
        unitPrice = (item['price_per_unit'] as num?)?.toDouble() ?? unitPrice;
      }
      final currentStock = (item['stock_quantity'] as num?)?.toInt() ?? 0;
      remainingStock = currentStock - quantity;
      await db.update(
        'salesbuddy_inventory',
        {
          'stock_quantity': remainingStock,
          'updated_at': now,
          'sync_status': syncStatus,
        },
        where: 'id = ?',
        whereArgs: [item['id']],
      );
    }

    final total = quantity * unitPrice;
    final saleId = await db.insert('salesbuddy_sales', {
      'item_name': canonicalName,
      'quantity_sold': quantity,
      'total_amount': total,
      'created_at': now,
      'sync_status': syncStatus,
    });

    return {
      'id': saleId,
      'item_name': canonicalName,
      'quantity_sold': quantity,
      'total_amount': total,
      'remaining_stock': remainingStock,
      'created_at': now,
      'sync_status': syncStatus,
    };
  }

  // ─── Sync Engine (SQLite -> Supabase) ───────────────────────────────────────

  Future<int> getPendingSyncCount() async {
    final db = await database;
    final txCount = Sqflite.firstIntValue(
          await db.rawQuery(
              "SELECT COUNT(*) FROM localbook_transactions WHERE sync_status = 'pending'"),
        ) ??
        0;
    final invCount = Sqflite.firstIntValue(
          await db.rawQuery(
              "SELECT COUNT(*) FROM salesbuddy_inventory WHERE sync_status = 'pending'"),
        ) ??
        0;
    final salesCount = Sqflite.firstIntValue(
          await db.rawQuery(
              "SELECT COUNT(*) FROM salesbuddy_sales WHERE sync_status = 'pending'"),
        ) ??
        0;
    return txCount + invCount + salesCount;
  }

  /// Flushes pending offline SQLite mutations to Supabase when connectivity returns.
  Future<int> syncPendingToSupabase(SupabaseClient client) async {
    final userId = client.auth.currentUser?.id;
    if (userId == null) return 0;

    final db = await database;
    int synced = 0;

    final pendingTx = await db.query(
      'localbook_transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
    for (final row in pendingTx) {
      try {
        await client.from('localbook_transactions').insert({
          'user_id': userId,
          'amount': row['amount'],
          'type': row['type'],
          'category': row['category'],
          'notes': row['notes'],
        });
        await db.update(
          'localbook_transactions',
          {'sync_status': 'synced'},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        synced++;
      } catch (e) {
        debugPrint('[LocaLLM/SQLite] Sync tx failed: $e');
      }
    }

    final pendingSales = await db.query(
      'salesbuddy_sales',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
    for (final row in pendingSales) {
      try {
        await client.from('salesbuddy_sales').insert({
          'user_id': userId,
          'item_name': row['item_name'],
          'quantity_sold': row['quantity_sold'],
          'total_amount': row['total_amount'],
        });
        await db.update(
          'salesbuddy_sales',
          {'sync_status': 'synced'},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        synced++;
      } catch (e) {
        debugPrint('[LocaLLM/SQLite] Sync sale failed: $e');
      }
    }

    return synced;
  }
}
