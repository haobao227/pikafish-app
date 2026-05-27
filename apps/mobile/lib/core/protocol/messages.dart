sealed class ServerMessage {
  const ServerMessage();

  factory ServerMessage.fromJson(Map<String, dynamic> json) {
    final type = _requiredString(json, 'type');

    return switch (type) {
      'analysis_state' => AnalysisStateMessage.fromJson(json),
      'analysis_update' => AnalysisUpdate.fromJson(json),
      'analysis_error' => AnalysisError.fromJson(json),
      'analysis_queued' => AnalysisQueued.fromJson(json),
      _ => throw FormatException('Unknown server message type: $type'),
    };
  }
}

class AnalysisStateMessage extends ServerMessage {
  AnalysisStateMessage({required this.active, this.fen, this.multipv});

  factory AnalysisStateMessage.fromJson(Map<String, dynamic> json) {
    return AnalysisStateMessage(
      active: _requiredBool(json, 'active'),
      fen: _optionalString(json, 'fen'),
      multipv: _optionalMultiPv(json, 'multipv'),
    );
  }

  final bool active;
  final String? fen;
  final int? multipv;
}

class AnalysisUpdate extends ServerMessage {
  AnalysisUpdate({
    required this.fen,
    required this.maxDepth,
    required this.elapsedMs,
    required List<AnalysisLineDto> lines,
    this.nodes,
    this.nps,
    this.debug,
  }) : lines = List<AnalysisLineDto>.unmodifiable(lines);

  factory AnalysisUpdate.fromJson(Map<String, dynamic> json) {
    return AnalysisUpdate(
      fen: _requiredString(json, 'fen'),
      maxDepth: _requiredNonNegativeInt(json, 'maxDepth'),
      elapsedMs: _requiredNonNegativeInt(json, 'elapsedMs'),
      nodes: _optionalNonNegativeInt(json, 'nodes'),
      nps: _optionalNonNegativeInt(json, 'nps'),
      lines: _requiredList(json, 'lines', AnalysisLineDto.fromJson),
      debug: _optionalObject(json, 'debug', AnalysisDebugDto.fromJson),
    );
  }

  final String fen;
  final int maxDepth;
  final int elapsedMs;
  final int? nodes;
  final int? nps;
  final List<AnalysisLineDto> lines;
  final AnalysisDebugDto? debug;
}

class AnalysisDebugDto {
  const AnalysisDebugDto({required this.lineCount});

  factory AnalysisDebugDto.fromJson(Map<String, dynamic> json) {
    return AnalysisDebugDto(
      lineCount: _requiredNonNegativeInt(json, 'lineCount'),
    );
  }

  final int lineCount;
}

class AnalysisLineDto {
  AnalysisLineDto({
    required this.multipv,
    required this.depth,
    required List<String> pv,
    required List<String> pvCn,
    required List<AnalysisArrowDto> arrows,
    required this.raw,
    this.scoreCp,
    this.mate,
  }) : pv = List<String>.unmodifiable(pv),
       pvCn = List<String>.unmodifiable(pvCn),
       arrows = List<AnalysisArrowDto>.unmodifiable(arrows);

  factory AnalysisLineDto.fromJson(Map<String, dynamic> json) {
    return AnalysisLineDto(
      multipv: _requiredMultiPv(json, 'multipv'),
      depth: _requiredNonNegativeInt(json, 'depth'),
      scoreCp: _optionalInt(json, 'scoreCp'),
      mate: _optionalInt(json, 'mate'),
      pv: _requiredStringList(json, 'pv'),
      pvCn: _requiredStringList(json, 'pvCn'),
      arrows: _requiredList(json, 'arrows', AnalysisArrowDto.fromJson),
      raw: _requiredString(json, 'raw'),
    );
  }

  final int multipv;
  final int depth;
  final int? scoreCp;
  final int? mate;
  final List<String> pv;
  final List<String> pvCn;
  final List<AnalysisArrowDto> arrows;
  final String raw;
}

class AnalysisArrowDto {
  const AnalysisArrowDto({
    required this.from,
    required this.to,
    required this.rank,
    this.color,
  });

  factory AnalysisArrowDto.fromJson(Map<String, dynamic> json) {
    return AnalysisArrowDto(
      from: _requiredString(json, 'from'),
      to: _requiredString(json, 'to'),
      rank: _requiredMultiPv(json, 'rank'),
      color: _optionalString(json, 'color'),
    );
  }

  final String from;
  final String to;
  final int rank;
  final String? color;
}

class AnalysisError extends ServerMessage {
  const AnalysisError({
    this.code = 'LOCAL_ERROR',
    required this.message,
    this.retryable = false,
    this.details,
  });

  factory AnalysisError.fromJson(Map<String, dynamic> json) {
    return AnalysisError(
      code: _optionalString(json, 'code') ?? 'UNKNOWN_ERROR',
      message: _requiredString(json, 'message'),
      retryable: _optionalBool(json, 'retryable') ?? false,
      details: _optionalJsonMap(json, 'details'),
    );
  }

  final String code;
  final String message;
  final bool retryable;
  final Map<String, dynamic>? details;
}

class AnalysisQueued extends ServerMessage {
  const AnalysisQueued({required this.position, required this.maxQueue});

  factory AnalysisQueued.fromJson(Map<String, dynamic> json) {
    return AnalysisQueued(
      position: _requiredPositiveInt(json, 'position'),
      maxQueue: _requiredNonNegativeInt(json, 'maxQueue'),
    );
  }

  final int position;
  final int maxQueue;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected boolean field "$key"');
}

bool? _optionalBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected boolean field "$key"');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Expected integer field "$key"');
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  throw FormatException('Expected integer field "$key"');
}

int _requiredNonNegativeInt(Map<String, dynamic> json, String key) {
  final value = _requiredInt(json, key);
  return _validateNonNegative(value, key);
}

int _requiredPositiveInt(Map<String, dynamic> json, String key) {
  final value = _requiredInt(json, key);
  if (value > 0) {
    return value;
  }
  throw FormatException('Expected "$key" to be positive');
}

int? _optionalNonNegativeInt(Map<String, dynamic> json, String key) {
  final value = _optionalInt(json, key);
  if (value == null) {
    return null;
  }
  return _validateNonNegative(value, key);
}

int _validateNonNegative(int value, String key) {
  if (value >= 0) {
    return value;
  }
  throw FormatException('Expected "$key" to be non-negative');
}

int _requiredMultiPv(Map<String, dynamic> json, String key) {
  final value = _requiredInt(json, key);
  return _validateMultiPv(value, key);
}

int? _optionalMultiPv(Map<String, dynamic> json, String key) {
  final value = _optionalInt(json, key);
  if (value == null) {
    return null;
  }
  return _validateMultiPv(value, key);
}

int _validateMultiPv(int value, String key) {
  if (value == 1 || value == 2 || value == 3) {
    return value;
  }
  throw FormatException('Expected "$key" to be 1, 2, or 3');
}

List<T> _requiredList<T>(
  Map<String, dynamic> json,
  String key,
  T Function(Map<String, dynamic>) parse,
) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Expected list field "$key"');
  }

  return value
      .map((item) {
        if (item is Map<String, dynamic>) {
          return parse(item);
        }
        throw FormatException('Expected object item in "$key"');
      })
      .toList(growable: false);
}

List<String> _requiredStringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('Expected list field "$key"');
  }

  return value
      .map((item) {
        if (item is String) {
          return item;
        }
        throw FormatException('Expected string item in "$key"');
      })
      .toList(growable: false);
}

T? _optionalObject<T>(
  Map<String, dynamic> json,
  String key,
  T Function(Map<String, dynamic>) parse,
) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is Map<String, dynamic>) {
    return parse(value);
  }
  throw FormatException('Expected object field "$key"');
}

Map<String, dynamic>? _optionalJsonMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is Map<String, dynamic>) {
    return Map<String, dynamic>.unmodifiable(value);
  }
  throw FormatException('Expected object field "$key"');
}
