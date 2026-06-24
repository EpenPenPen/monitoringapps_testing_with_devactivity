import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DevActivity {
  static final DevActivity instance = DevActivity._init();
  static Database? _database;

  final Dio _dio = Dio();
  final Logger log = Logger();

  DevActivity._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb('test_mobile.db');
    return _database!;
  }

  Future<Database> _initDb(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    log.i('DB Path: $path');

    return await openDatabase(
      path,
      version: 1,
    );
  }

  Future<void> fetchAndSave({
    required String apiUrl,
    required String tableName,
    bool recreateTable = true,
  }) async {
    try {
      log.i('Start fetch API');
      log.i('URL: $apiUrl');

      final response = await _dio.get(apiUrl);

      log.i('API success');
      log.d('Status code: ${response.statusCode}');
      log.d('Raw response type: ${response.data.runtimeType}');

      dynamic body = response.data;

      if (body is String) {
        body = jsonDecode(body);
      }

      if (body is! Map<String, dynamic>) {
        throw Exception('Format response bukan Map<String, dynamic>');
      }

      await processJsonMap(
        jsonMap: body,
        tableName: tableName,
        recreateTable: recreateTable,
      );

      log.i('Fetch dan simpan ke DB selesai');
    } on DioException catch (e, s) {
      log.e(
        'Dio error saat fetch API',
        error: e.response?.data ?? e.message,
        stackTrace: s,
      );
      rethrow;
    } catch (e, s) {
      log.e(
        'General error saat fetchAndSave',
        error: e,
        stackTrace: s,
      );
      rethrow;
    }
  }

  Future<void> processJsonMap({
    required Map<String, dynamic> jsonMap,
    required String tableName,
    bool recreateTable = true,
  }) async {
    try {
      final headers = List<String>.from(jsonMap['header'] ?? []);
      final rows = List.from(jsonMap['data'] ?? []);
      final metadata = jsonMap['info']?['metadata'] as Map<String, dynamic>?;

      log.i('Process JSON ke SQLite');
      log.d('Headers count: ${headers.length}');
      log.d('Rows count: ${rows.length}');
      log.d('Headers: $headers');

      if (headers.isEmpty) {
        throw Exception('Header tidak ditemukan');
      }

      if (recreateTable) {
        await dropTable(tableName: tableName);
        log.i('Table lama di-drop: $tableName');
      }

      await createTable(
        tableName: tableName,
        headers: headers,
        metadata: metadata,
      );

      await insertRows(
        tableName: tableName,
        headers: headers,
        rows: rows,
      );

      final insertedData = await getData(tableName: tableName);
      log.i('Jumlah data dalam table $tableName: ${insertedData.length}');
    } catch (e, s) {
      log.e(
        'Error saat processJsonMap',
        error: e,
        stackTrace: s,
      );
      rethrow;
    }
  }

  Future<void> createTable({
    required String tableName,
    required List<String> headers,
    Map<String, dynamic>? metadata,
  }) async {
    final db = await database;
    final List<dynamic>? types = metadata?['type'];

    final List<String> columns = [];

    for (int i = 0; i < headers.length; i++) {
      final columnName = _sanitize(headers[i]);
      final rawType =
          (types != null && i < types.length) ? types[i]?.toString() : null;

      final sqliteType = _mapType(rawType);
      columns.add('$columnName $sqliteType');
    }

    final sql = '''
      CREATE TABLE IF NOT EXISTS $tableName (
        ${columns.join(', ')}
      )
    ''';

    log.i('Create table: $tableName');
    log.d('SQL: $sql');

    await db.execute(sql);
  }

  Future<void> insertRows({
    required String tableName,
    required List<String> headers,
    required List rows,
  }) async {
    final db = await database;

    log.i('Mulai insert ${rows.length} rows ke $tableName');

    await db.transaction((txn) async {
      for (final row in rows) {
        if (row is! List) continue;

        final Map<String, dynamic> rowMap = {};

        for (int i = 0; i < headers.length; i++) {
          final key = _sanitize(headers[i]);
          final value = i < row.length ? row[i] : null;
          rowMap[key] = value;
        }

        await txn.insert(
          tableName,
          rowMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    log.i('Insert rows selesai');
  }

  Future<List<Map<String, dynamic>>> getData({
    required String tableName,
  }) async {
    final db = await database;
    return await db.query(tableName);
  }

  // Untuk menggunakan search Query
  Future<List<Map<String, dynamic>>> query({required String sql}) async {
    final db = await database;
    return await db.rawQuery(sql);
  }

  // untuk melakukan Drop Table
  Future<void> dropTable({
    required String tableName,
  }) async {
    final db = await database;
    await db.execute('DROP TABLE IF EXISTS $tableName');
  }

  Future<bool> isTableExists({
    required String tableName,
  }) async {
    final db = await database;

    final result = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );

    return result.isNotEmpty;
  }

  String _mapType(String? type) {
    if (type == null) return 'TEXT';

    final t = type.toLowerCase();

    if (t.contains('int')) return 'INTEGER';
    if (t.contains('double') ||
        t.contains('float') ||
        t.contains('decimal') ||
        t.contains('real')) {
      return 'REAL';
    }
    if (t.contains('bool')) return 'INTEGER';

    return 'TEXT';
  }

  String _sanitize(String name) {
    return name.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
  }
}
