// Web stub for ProductLocalPair (laya/MLX native unavailable on web).
import 'dart:io';

import 'package:lastanswer/data_agents/product/product_cloud_resource.dart';
import 'package:lastanswer/data_journal/palette_lanes.dart';

final class ProductLocalPair {
  ProductLocalPair({
    required this.snapshotDir,
    this.maxLocalCalls = 6,
    this.resource = 'qwen',
    this.routeWithLaya = true,
    this.model,
  });

  final String snapshotDir;
  final int maxLocalCalls;
  final String resource;
  final bool routeWithLaya;
  final String? model;

  static final pairs = <String, ProductLocalPair>{};
  static final cloudBudget = ProductCloudBudget(
    File('${Platform.environment['HOME']}/Library/Application Support/dev.xsoulspace.lastAnswer/product_cloud_comparison_budget.json'),
  );

  static String? harnessPrimaryModel([dynamic palette]) => null;

  static Future<Map<String, Object?>> preflightCloud({
    String? model,
    dynamic httpClient,
    Map<String, String>? environment,
  }) async => {'ok': true, 'free': true};

  Map<String, Object?> toJson() => {'resource': resource};

  dynamic runtime;
  dynamic laya;
  dynamic qwen;
}
