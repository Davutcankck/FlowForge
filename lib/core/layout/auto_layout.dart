import 'dart:math' as math;
import 'dart:ui';

import '../catalog/node_catalog.dart';
import '../catalog/node_category.dart';
import '../models/workflow_edge.dart';
import '../models/workflow_model.dart';
import '../models/workflow_node.dart';

/// [AutoLayout.compute] çıktısı — tek geometri doğruluk kaynağı.
///
/// `model` alanı içermez (çift doğruluk kaynağını önlemek için).
/// - [nodeRects]: Ham yerleşim koordinatları (negatif `y` içerebilir); exporter'lar bunu kullanır.
/// - [originOffset]: Negatif koordinatları pozitif tuval uzayına taşıyan ofset.
/// - [sceneRects]: `nodeRects + originOffset`; painter ve [CanvasHitTester] bunu kullanır.
/// - [canvasSize]: Tüm düğümleri + padding'i kapsayan dinamik tuval boyutu.
class LayoutResult {
  LayoutResult({
    required Map<String, Rect> nodeRects,
    required this.originOffset,
    required this.canvasSize,
  }) : nodeRects = Map.unmodifiable(nodeRects);

  final Map<String, Rect> nodeRects;
  final Offset originOffset;
  final Size canvasSize;

  /// Tuval/sahne koordinatlarındaki düğüm dikdörtgenleri (`nodeRects + originOffset`).
  Map<String, Rect> get sceneRects => Map.unmodifiable({
        for (final entry in nodeRects.entries)
          entry.key: entry.value.shift(originOffset),
      });
}

/// Akış düğümlerini otomatik ve deterministik olarak konumlandırır (SDD 5.2).
///
/// - Tüm düğümler (IF dahil) tek tip `140 x 60` boyutundadır.
/// - `x = derinlik * 250`; her yaprak ayrı satır kaplar (`satır * 120`).
/// - İç düğümün `y` değeri kendi alt ağacındaki ilk ve son yaprak satırının ortasıdır;
///   ana ağaç kök `y = 0` olacak şekilde kaydırılır.
/// - Döngülü (cycle) akışlarda `visited` koruması ile sonsuz döngüye girmez.
/// - Bağlantısız (orphan) düğümler ana akışın altına deterministik yerleştirilir.
class AutoLayout {
  const AutoLayout();

  static const double nodeWidth = 140.0;
  static const double nodeHeight = 60.0;
  static const double xSpacing = 250.0;
  static const double ySpacing = 120.0;
  static const double ifBranchOffset = 60.0;
  static const double verticalDepthSpacing = 140.0;
  static const double verticalSiblingSpacing = 180.0;
  static const double verticalIfBranchOffset = 90.0;
  static const double canvasPadding = 80.0;
  static const double minCanvasWidth = 420.0;
  static const double minCanvasHeight = 320.0;

  /// Model için deterministik [LayoutResult] hesaplar; [model]'i değiştirmez.
  LayoutResult compute(WorkflowModel model) {
    if (model.nodes.isEmpty) {
      return LayoutResult(
        nodeRects: const {},
        originOffset: Offset.zero,
        canvasSize: const Size(minCanvasWidth, minCanvasHeight),
      );
    }

    final nodeById = <String, WorkflowNode>{
      for (final node in model.nodes) node.id: node,
    };

    final outgoing = <String, List<WorkflowEdge>>{};
    final inDegree = <String, int>{
      for (final node in model.nodes) node.id: 0,
    };

    for (final edge in model.edges) {
      if (!nodeById.containsKey(edge.fromId) ||
          !nodeById.containsKey(edge.toId)) {
        continue;
      }
      outgoing.putIfAbsent(edge.fromId, () => []).add(edge);
      inDegree[edge.toId] = (inDegree[edge.toId] ?? 0) + 1;
    }

    for (final edges in outgoing.values) {
      edges.sort((a, b) => a.outputIndex.compareTo(b.outputIndex));
    }

    final roots = <String>[];
    final rootSet = <String>{};

    for (final node in model.nodes) {
      final template = NodeCatalog.byKey(node.templateKey);
      if (template?.category == NodeCategory.trigger && rootSet.add(node.id)) {
        roots.add(node.id);
      }
    }

    for (final node in model.nodes) {
      if ((inDegree[node.id] ?? 0) == 0 && rootSet.add(node.id)) {
        roots.add(node.id);
      }
    }

    if (roots.isEmpty) {
      roots.add(model.nodes.first.id);
    }

    final visited = <String>{};
    final positions = <String, Offset>{};
    var isFirstComponent = true;
    var maxPlacedY = 0.0;

    void layoutComponent(String startId) {
      var nextLeafRow = 0;
      final compDepth = <String, int>{};
      final compRawY = <String, double>{};

      (double, double) dfs(String nodeId, int depth) {
        compDepth[nodeId] = depth;
        final edges = outgoing[nodeId] ?? const <WorkflowEdge>[];

        var hasChild = false;
        var firstLeafY = 0.0;
        var lastLeafY = 0.0;

        for (final edge in edges) {
          if (!visited.add(edge.toId)) continue;
          final (childFirst, childLast) = dfs(edge.toId, depth + 1);
          if (!hasChild) {
            firstLeafY = childFirst;
            hasChild = true;
          }
          lastLeafY = childLast;
        }

        if (!hasChild) {
          final leafY = nextLeafRow * ySpacing;
          nextLeafRow++;
          compRawY[nodeId] = leafY;
          return (leafY, leafY);
        }

        final centerY = (firstLeafY + lastLeafY) / 2.0;
        compRawY[nodeId] = centerY;
        return (firstLeafY, lastLeafY);
      }

      visited.add(startId);
      dfs(startId, 0);

      final rootRawY = compRawY[startId] ?? 0.0;
      double shiftY;
      if (isFirstComponent) {
        // Ana bileşende kök düğüm y = 0 olacak şekilde kaydırılır (SDD 5.2).
        shiftY = -rootRawY;
        isFirstComponent = false;
      } else {
        final compMinRawY = compRawY.values.reduce(math.min);
        final targetMinY = maxPlacedY + ySpacing;
        shiftY = targetMinY - compMinRawY;
      }

      for (final entry in compRawY.entries) {
        final id = entry.key;
        final x = (compDepth[id] ?? 0) * xSpacing;
        final y = entry.value + shiftY;
        positions[id] = Offset(x, y);
        if (y > maxPlacedY) {
          maxPlacedY = y;
        }
      }
    }

    for (final rootId in roots) {
      if (!visited.contains(rootId)) {
        layoutComponent(rootId);
      }
    }

    for (final node in model.nodes) {
      if (!visited.contains(node.id)) {
        layoutComponent(node.id);
      }
    }

    final nodeRects = <String, Rect>{};
    var minX = double.infinity;
    var minY = double.infinity;
    var maxRight = double.negativeInfinity;
    var maxBottom = double.negativeInfinity;

    for (final node in model.nodes) {
      final pos = positions[node.id] ?? Offset.zero;
      final rect = Rect.fromLTWH(pos.dx, pos.dy, nodeWidth, nodeHeight);
      nodeRects[node.id] = rect;

      if (rect.left < minX) minX = rect.left;
      if (rect.top < minY) minY = rect.top;
      if (rect.right > maxRight) maxRight = rect.right;
      if (rect.bottom > maxBottom) maxBottom = rect.bottom;
    }

    final originOffset = Offset(canvasPadding - minX, canvasPadding - minY);
    final canvasWidth = math.max(
      minCanvasWidth,
      (maxRight - minX) + canvasPadding * 2,
    );
    final canvasHeight = math.max(
      minCanvasHeight,
      (maxBottom - minY) + canvasPadding * 2,
    );

    return LayoutResult(
      nodeRects: nodeRects,
      originOffset: originOffset,
      canvasSize: Size(canvasWidth, canvasHeight),
    );
  }

  /// Mobil önizleme ekranı için yukarıdan aşağıya (dikey) [LayoutResult] hesaplar.
  ///
  /// - Derinlik yukarıdan aşağıya (`y = derinlik * 140`) ilerler.
  /// - IF dallarında `true` kolu sola (`-90`), `false` kolu sağa (`+90`) ayrılır;
  ///   aynı derinlikteki kardeş düğümler yatayda `180` birim aralıkla dizilir.
  /// - Dışa aktarılan n8n JSON ve draw.io dosyaları yatay [compute] metodunu
  ///   kullanmaya devam eder.
  LayoutResult computeVertical(WorkflowModel model) {
    final horizontal = compute(model);
    if (horizontal.nodeRects.isEmpty) {
      return horizontal;
    }

    final verticalRects = <String, Rect>{};
    var minX = double.infinity;
    var minY = double.infinity;
    var maxRight = double.negativeInfinity;
    var maxBottom = double.negativeInfinity;

    for (final entry in horizontal.nodeRects.entries) {
      final hRect = entry.value;
      final depth = hRect.left / xSpacing;
      // Yataydaki y (dal/sıra) ofsetini dikey görünümde x eksenine (180/120 = 1.5x) taşı
      final vx = (hRect.top / ySpacing) * verticalSiblingSpacing;
      final vy = depth * verticalDepthSpacing;

      final vRect = Rect.fromLTWH(vx, vy, nodeWidth, nodeHeight);
      verticalRects[entry.key] = vRect;

      if (vRect.left < minX) minX = vRect.left;
      if (vRect.top < minY) minY = vRect.top;
      if (vRect.right > maxRight) maxRight = vRect.right;
      if (vRect.bottom > maxBottom) maxBottom = vRect.bottom;
    }

    final originOffset = Offset(canvasPadding - minX, canvasPadding - minY);
    final canvasWidth = math.max(
      minCanvasWidth,
      (maxRight - minX) + canvasPadding * 2,
    );
    final canvasHeight = math.max(
      minCanvasHeight,
      (maxBottom - minY) + canvasPadding * 2,
    );

    return LayoutResult(
      nodeRects: verticalRects,
      originOffset: originOffset,
      canvasSize: Size(canvasWidth, canvasHeight),
    );
  }
}
