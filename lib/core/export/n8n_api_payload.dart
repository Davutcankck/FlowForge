import 'dart:convert';

import '../layout/auto_layout.dart';
import '../models/workflow_model.dart';
import 'n8n_exporter.dart';

/// n8n REST API (`POST {baseUrl}/workflows`) gövde üreticisi (SDD 15.2 / R-13).
///
/// Yalnızca `name`, `nodes`, `connections`, `settings` kök anahtarlarını içerir;
/// import dosyasına özgü `active`, `pinData`, `meta` alanları çıkarılır.
class N8nApiPayload {
  const N8nApiPayload({
    this.exporter = const N8nExporter(),
  });

  final N8nExporter exporter;

  Map<String, dynamic> toMap(
    WorkflowModel model, {
    LayoutResult? layout,
  }) {
    final full = exporter.toMap(model, layout: layout);
    return <String, dynamic>{
      'name': full['name'],
      'nodes': full['nodes'],
      'connections': full['connections'],
      'settings': full['settings'],
    };
  }

  String encode(
    WorkflowModel model, {
    LayoutResult? layout,
  }) {
    final map = toMap(model, layout: layout);
    return '${jsonEncode(map)}\n'.replaceAll('\r', '');
  }
}
