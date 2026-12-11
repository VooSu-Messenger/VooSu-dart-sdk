import 'package:voosu_sdk/src/domain/media/uploaded_file.dart';

// Typed content сообщения. Wire-формат:
//   текст:  "строка"
//   image:  {"image": {"ref": "f...", "mime": "image/jpeg", "size": 123, "width": 1280, "height": 720, "thumb": "f..."}}
//   video:  {"video": {"ref": "...", "mime": "video/mp4", "duration": 12.5, "thumb": "..."}}
//   audio:  {"audio": {"ref": "...", "mime": "audio/mpeg", "duration": 180}}
//   file:   {"file":  {"ref": "...", "mime": "...", "name": "doc.pdf", "size": 456}}
sealed class MessageContent {
  const MessageContent();

  // Значение для поля `content` в {pub} (передаётся в sendMessage)
  dynamic toWire();

  // Простой текст
  factory MessageContent.text(String text) = TextContent;

  // Изображение по ссылке на загруженный файл
  factory MessageContent.image({
    required String ref,
    String? mime,
    int? size,
    int? width,
    int? height,
    String? thumb,
    Map<String, dynamic>? extra,
  }) = ImageContent;

  // Видео по ссылке на загруженный файл
  factory MessageContent.video({
    required String ref,
    String? mime,
    int? size,
    num? duration,
    int? width,
    int? height,
    String? thumb,
    Map<String, dynamic>? extra,
  }) = VideoContent;

  // Аудио по ссылке на загруженный файл
  factory MessageContent.audio({
    required String ref,
    String? mime,
    int? size,
    num? duration,
    Map<String, dynamic>? extra,
  }) = AudioContent;

  // Произвольный файл по ссылке на загруженный файл
  factory MessageContent.file({
    required String ref,
    String? mime,
    String? name,
    int? size,
    Map<String, dynamic>? extra,
  }) = FileContent;

  // Image из результата upload
  factory MessageContent.imageFrom(
    UploadedFile file, {
    int? width,
    int? height,
    String? thumb,
    Map<String, dynamic>? extra,
  }) {
    return ImageContent(
      ref: file.fileId,
      mime: file.mime,
      size: file.size,
      width: width,
      height: height,
      thumb: thumb,
      extra: extra,
    );
  }

  // Video из результата upload
  factory MessageContent.videoFrom(
    UploadedFile file, {
    num? duration,
    int? width,
    int? height,
    String? thumb,
    Map<String, dynamic>? extra,
  }) {
    return VideoContent(
      ref: file.fileId,
      mime: file.mime,
      size: file.size,
      duration: duration,
      width: width,
      height: height,
      thumb: thumb,
      extra: extra,
    );
  }

  // Audio из результата upload
  factory MessageContent.audioFrom(
    UploadedFile file, {
    num? duration,
    Map<String, dynamic>? extra,
  }) {
    return AudioContent(
      ref: file.fileId,
      mime: file.mime,
      size: file.size,
      duration: duration,
      extra: extra,
    );
  }

  // File из результата upload
  factory MessageContent.fileFrom(
    UploadedFile file, {
    Map<String, dynamic>? extra,
  }) {
    return FileContent(
      ref: file.fileId,
      mime: file.mime,
      name: file.name,
      size: file.size,
      extra: extra,
    );
  }

  // Разобрать `content` из {data}/{pub}. Строка -> [TextContent], map с ключом image/video/audio/file -> соответствующий тип, иначе null
  static MessageContent? fromWire(dynamic wire) {
    if (wire is String) {
      return TextContent(wire);
    }

    if (wire is! Map) {
      return null;
    }

    final image = wire['image'];
    if (image is Map) {
      return ImageContent._fromMap(image);
    }

    final video = wire['video'];
    if (video is Map) {
      return VideoContent._fromMap(video);
    }

    final audio = wire['audio'];
    if (audio is Map) {
      return AudioContent._fromMap(audio);
    }

    final file = wire['file'];
    if (file is Map) {
      return FileContent._fromMap(file);
    }

    return null;
  }
}

// Убрать null и слить дополнительные поля (extra не перекрывает базовые)
Map<String, dynamic> _compact(
  Map<String, dynamic> base,
  Map<String, dynamic>? extra,
) {
  final out = <String, dynamic>{};
  if (extra != null) {
    out.addAll(extra);
  }

  base.forEach((key, value) {
    if (value != null) {
      out[key] = value;
    }
  });
  return out;
}

// Достать неизвестные ключи, чтобы не терять их при roundtrip
Map<String, dynamic>? _extraOf(Map map, Set<String> known) {
  final out = <String, dynamic>{};
  map.forEach((key, value) {
    if (key is String && !known.contains(key)) {
      out[key] = value;
    }
  });
  return out.isEmpty ? null : out;
}

int? _asInt(dynamic v) => v is num ? v.toInt() : null;

// Текстовое сообщение
class TextContent extends MessageContent {
  final String text;

  const TextContent(this.text);

  @override
  dynamic toWire() => text;
}

// Изображение
class ImageContent extends MessageContent {
  final String ref;
  final String? mime;
  final int? size;
  final int? width;
  final int? height;
  final String? thumb;
  final Map<String, dynamic>? extra;

  const ImageContent({
    required this.ref,
    this.mime,
    this.size,
    this.width,
    this.height,
    this.thumb,
    this.extra,
  });

  static const _known = {'ref', 'mime', 'size', 'width', 'height', 'thumb'};

  factory ImageContent._fromMap(Map m) {
    return ImageContent(
      ref: (m['ref'] ?? '').toString(),
      mime: m['mime'] as String?,
      size: _asInt(m['size']),
      width: _asInt(m['width']),
      height: _asInt(m['height']),
      thumb: m['thumb'] as String?,
      extra: _extraOf(m, _known),
    );
  }

  @override
  dynamic toWire() {
    return {
      'image': _compact({
        'ref': ref,
        'mime': mime,
        'size': size,
        'width': width,
        'height': height,
        'thumb': thumb,
      }, extra),
    };
  }
}

// Видео
class VideoContent extends MessageContent {
  final String ref;
  final String? mime;
  final int? size;
  final num? duration;
  final int? width;
  final int? height;
  final String? thumb;
  final Map<String, dynamic>? extra;

  const VideoContent({
    required this.ref,
    this.mime,
    this.size,
    this.duration,
    this.width,
    this.height,
    this.thumb,
    this.extra,
  });

  static const _known = {
    'ref',
    'mime',
    'size',
    'duration',
    'width',
    'height',
    'thumb',
  };

  factory VideoContent._fromMap(Map m) {
    return VideoContent(
      ref: (m['ref'] ?? '').toString(),
      mime: m['mime'] as String?,
      size: _asInt(m['size']),
      duration: m['duration'] as num?,
      width: _asInt(m['width']),
      height: _asInt(m['height']),
      thumb: m['thumb'] as String?,
      extra: _extraOf(m, _known),
    );
  }

  @override
  dynamic toWire() {
    return {
      'video': _compact({
        'ref': ref,
        'mime': mime,
        'size': size,
        'duration': duration,
        'width': width,
        'height': height,
        'thumb': thumb,
      }, extra),
    };
  }
}

// Аудио
class AudioContent extends MessageContent {
  final String ref;
  final String? mime;
  final int? size;
  final num? duration;
  final Map<String, dynamic>? extra;

  const AudioContent({
    required this.ref,
    this.mime,
    this.size,
    this.duration,
    this.extra,
  });

  static const _known = {'ref', 'mime', 'size', 'duration'};

  factory AudioContent._fromMap(Map m) {
    return AudioContent(
      ref: (m['ref'] ?? '').toString(),
      mime: m['mime'] as String?,
      size: _asInt(m['size']),
      duration: m['duration'] as num?,
      extra: _extraOf(m, _known),
    );
  }

  @override
  dynamic toWire() {
    return {
      'audio': _compact({
        'ref': ref,
        'mime': mime,
        'size': size,
        'duration': duration,
      }, extra),
    };
  }
}

// Произвольный файл
class FileContent extends MessageContent {
  final String ref;
  final String? mime;
  final String? name;
  final int? size;
  final Map<String, dynamic>? extra;

  const FileContent({
    required this.ref,
    this.mime,
    this.name,
    this.size,
    this.extra,
  });

  static const _known = {'ref', 'mime', 'name', 'size'};

  factory FileContent._fromMap(Map m) {
    return FileContent(
      ref: (m['ref'] ?? '').toString(),
      mime: m['mime'] as String?,
      name: m['name'] as String?,
      size: _asInt(m['size']),
      extra: _extraOf(m, _known),
    );
  }

  @override
  dynamic toWire() {
    return {
      'file': _compact({
        'ref': ref,
        'mime': mime,
        'name': name,
        'size': size,
      }, extra),
    };
  }
}
