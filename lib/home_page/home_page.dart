import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../core/DevActivity.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Logger log = Logger();

  late Future<List<Map<String, dynamic>>> futureMenu;

  @override
  void initState() {
    super.initState();
    futureMenu = _getMenu();
  }

  Future<List<Map<String, dynamic>>> _getMenu() async {
    try {
      final result = await DevActivity.instance.query(
        sql: "SELECT DISTINCT menucode, menudesc FROM menu_table",
      );

      log.i("Menu result: $result");
      return result;
    } catch (e) {
      log.e("Error get menu: $e");
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Menu Grid"),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: futureMenu,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text("Terjadi error: ${snapshot.error}"),
            );
          }

          final data = snapshot.data ?? [];

          if (data.isEmpty) {
            return const Center(
              child: Text("Menu tidak tersedia"),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: data.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.1,
            ),
            itemBuilder: (context, index) {
              final item = data[index];

              return Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          "Klik: ${item['menudesc']?.toString() ?? ''}",
                        ),
                      ),
                    );
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.menu, size: 40),
                      const SizedBox(height: 10),
                      Text(
                        item['menudesc']?.toString() ?? 'No Description',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item['menucode']?.toString() ?? '',
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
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
