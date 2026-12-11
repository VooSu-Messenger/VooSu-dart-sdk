class GetOptsType {
  DateTime? ims;
  int? limit;
  String? topic;
  String? user;

  GetOptsType({this.ims, this.limit, this.topic, this.user});

  static GetOptsType fromMessage(Map<String, dynamic> msg) {
    return GetOptsType(
      ims: msg['ims'],
      limit: msg['limit'],
      topic: msg['topic'],
      user: msg['user'],
    );
  }

  Map<String, dynamic> toMap() {
    var map = {
      'ims': ims?.toIso8601String(),
      'limit': limit,
      'topic': topic,
      'user': user,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

class GetDataType {
  int? since;
  int? before;
  int? limit;

  GetDataType({this.since, this.limit, this.before});

  static GetDataType fromMessage(Map<String, dynamic> msg) {
    return GetDataType(
      since: msg['since'],
      before: msg['before'],
      limit: msg['limit'],
    );
  }

  Map<String, dynamic> toMap() {
    var map = {'since': since, 'before': before, 'limit': limit};
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

class GetFindType {
  String? query;
  String? topic;
  int? limit;

  GetFindType({this.query, this.topic, this.limit});

  static GetFindType fromMessage(Map<String, dynamic> msg) {
    return GetFindType(
      query: msg['query']?.toString() ?? msg['q']?.toString(),
      topic: msg['topic']?.toString(),
      limit: msg['limit'] is int
          ? msg['limit'] as int
          : int.tryParse('${msg['limit']}'),
    );
  }

  Map<String, dynamic> toMap() {
    var map = {'query': query, 'topic': topic, 'limit': limit};
    map.removeWhere((key, value) => value == null);
    return map;
  }
}

class GetQuery {
  String? topic;
  bool? cred;
  bool? tags;
  String? what;
  GetOptsType? desc;
  GetOptsType? sub;
  GetDataType? data;
  GetDataType? del;
  GetFindType? find;

  GetQuery({
    this.topic,
    this.desc,
    this.sub,
    this.data,
    this.what,
    this.tags,
    this.cred,
    this.del,
    this.find,
  });

  static GetQuery fromMessage(Map<String, dynamic> msg) {
    return GetQuery(
      topic: msg['topic'],
      cred: msg['cred'],
      what: msg['what'],
      data: msg['data'] != null ? GetDataType.fromMessage(msg['data']) : null,
      del: msg['del'] != null ? GetDataType.fromMessage(msg['del']) : null,
      desc: msg['desc'] != null ? GetOptsType.fromMessage(msg['desc']) : null,
      sub: msg['sub'] != null ? GetOptsType.fromMessage(msg['sub']) : null,
      find: msg['find'] != null
          ? GetFindType.fromMessage(
              Map<String, dynamic>.from(msg['find'] as Map),
            )
          : null,
      tags: msg['tags'],
    );
  }

  Map<String, dynamic> toMap() {
    var map = {
      'topic': topic,
      'cred': cred,
      'what': what,
      'data': data?.toMap(),
      'del': del?.toMap(),
      'desc': desc?.toMap(),
      'sub': sub?.toMap(),
      'find': find?.toMap(),
      'tags': tags,
    };
    map.removeWhere((key, value) => value == null);
    return map;
  }
}
