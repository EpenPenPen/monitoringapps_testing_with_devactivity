import 'package:monitoring_apps_testing/core/DevActivity.dart';

import 'package:monitoring_apps_testing/core/DevActivity.dart';

class Utility {
  Future<void> setDbFromJson({
    required Map<String, dynamic> jsonMap,
    required String tableName,
  }) async {
    await DevActivity.instance.processJsonMap(
      jsonMap: jsonMap,
      tableName: tableName,
      recreateTable: true,
    );
  }
}
