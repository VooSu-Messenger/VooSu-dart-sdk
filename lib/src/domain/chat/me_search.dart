part of 'me.dart';

mixin MeSearchMixin on MeBase {
  /// Полнотекст по истории: `{get topic:me what=find}`.
  /// Хиты - в `ctrl.params['hits']`.
  Future<CtrlMessage> searchMessages(
    String query, {
    String? topic,
    int? limit,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return CtrlMessage(
        code: 200,
        params: {'what': 'find', 'count': 0, 'hits': []},
      );
    }
    final response = await getMeta(
      startMetaQuery()
          .withFind(query: trimmed, topic: topic, limit: limit)
          .build(),
    );
    return ProtocolResponse.asCtrl(response);
  }
}
