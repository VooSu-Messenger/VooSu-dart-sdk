import 'dart:math';

import 'package:voosu_sdk/src/core/utils/sorted_cache.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';

// Вычисление и вставка "дыр" (отсутствующих seq) в кэш сообщений чата
class MessageGaps {
  const MessageGaps._();

  static void updateDeletedRanges({
    required SortedCache<DataMessage> messages,
    required int minSeq,
    required bool noEarlierMsgs,
    required int localSeqId,
    required int topicSeq,
    required int maxSeq,
  }) {
    var ranges = <DataMessage>[];
    DataMessage prev;

    var first = messages.length > 0 ? messages.getAt(0) : null;

    if (first != null && minSeq > 1 && !noEarlierMsgs) {
      if (first.hi != null && (first.hi ?? 0) > 0) {
        if ((first.seq ?? 0) > 1) {
          first.seq = 1;
        }

        if ((first.hi ?? 0) < minSeq - 1) {
          first.hi = minSeq - 1;
        }

        prev = first;
      } else {
        prev = DataMessage(seq: 1, hi: minSeq - 1);
        ranges.add(prev);
      }
    } else {
      prev = DataMessage(seq: 0, hi: 0);
    }

    messages.forEach(
      (data, i) {
        if (data.seq! >= localSeqId) {
          return;
        }

        if (data.seq ==
            ((prev.hi != null && prev.hi! > 0) ? prev.hi : prev.seq)! + 1) {
          prev = data;
          return;
        }

        if (prev.hi != null && prev.hi != 0) {
          prev.hi = data.hi! > 0 ? data.hi : data.seq;
          return;
        }

        prev = DataMessage(
          seq: (data.hi! > 0 ? data.hi! : data.seq)! + 1,
          hi: data.hi! > 0 ? data.hi : data.seq,
        );
        ranges.add(prev);
      },
      null,
      null,
    );

    var last = messages.length > 0 ? messages.getLast() : null;
    var effectiveMaxSeq = max(topicSeq, maxSeq);
    if ((effectiveMaxSeq > 0 && last == null) ||
        (last != null &&
            (((last.hi != null && last.hi! > 0) ? last.hi : last.seq)! <
                effectiveMaxSeq))) {
      if (last != null && (last.hi != null && last.hi! > 0)) {
        last.hi = effectiveMaxSeq;
      } else {
        ranges.add(
          DataMessage(
            seq: last != null ? last.seq! + 1 : 1,
            hi: effectiveMaxSeq,
          ),
        );
      }
    }

    for (final gap in ranges) {
      messages.put([gap]);
    }
  }
}
