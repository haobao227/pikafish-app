class ParsedUciInfoLine {
  const ParsedUciInfoLine({
    required this.raw,
    required this.multipv,
    required this.pv,
    this.depth,
    this.scoreCp,
    this.mate,
    this.nodes,
    this.nps,
    this.elapsedMs,
  });

  final String raw;
  final int? depth;
  final int multipv;
  final int? scoreCp;
  final int? mate;
  final int? nodes;
  final int? nps;
  final int? elapsedMs;
  final List<String> pv;
}

ParsedUciInfoLine? parseUciInfoLine(String raw) {
  final tokens = raw.trim().split(RegExp(r'\s+'));
  if (tokens.isEmpty || tokens.first != 'info') {
    return null;
  }

  int? depth;
  var multipv = 1;
  int? scoreCp;
  int? mate;
  int? nodes;
  int? nps;
  int? elapsedMs;
  var pv = const <String>[];

  for (var index = 1; index < tokens.length; index += 1) {
    final token = tokens[index];
    switch (token) {
      case 'depth':
        final parsedDepth = _parseInt(_next(tokens, index));
        if (parsedDepth != null) {
          depth = parsedDepth;
          index += 1;
        }
        break;
      case 'multipv':
        final parsedMultipv = _parseInt(_next(tokens, index));
        if (parsedMultipv == null || parsedMultipv < 1 || parsedMultipv > 6) {
          return null;
        }
        multipv = parsedMultipv;
        index += 1;
        break;
      case 'score':
        final scoreKind = _next(tokens, index);
        final scoreValue = _parseInt(_next(tokens, index + 1));
        if (scoreKind == 'cp' && scoreValue != null) {
          scoreCp = scoreValue;
          mate = null;
          index += 2;
        } else if (scoreKind == 'mate' && scoreValue != null) {
          mate = scoreValue;
          scoreCp = null;
          index += 2;
        } else if (scoreKind == 'cp' || scoreKind == 'mate') {
          index += 1;
        }
        break;
      case 'nodes':
        final parsedNodes = _parseInt(_next(tokens, index));
        if (parsedNodes != null) {
          nodes = parsedNodes;
          index += 1;
        }
        break;
      case 'nps':
        final parsedNps = _parseInt(_next(tokens, index));
        if (parsedNps != null) {
          nps = parsedNps;
          index += 1;
        }
        break;
      case 'time':
        final parsedTime = _parseInt(_next(tokens, index));
        if (parsedTime != null) {
          elapsedMs = parsedTime;
          index += 1;
        }
        break;
      case 'pv':
        pv = tokens.sublist(index + 1);
        index = tokens.length;
        break;
      default:
        break;
    }
  }

  return ParsedUciInfoLine(
    raw: raw,
    depth: depth,
    multipv: multipv,
    scoreCp: scoreCp,
    mate: mate,
    nodes: nodes,
    nps: nps,
    elapsedMs: elapsedMs,
    pv: List<String>.unmodifiable(pv),
  );
}

String? _next(List<String> tokens, int index) {
  final nextIndex = index + 1;
  return nextIndex < tokens.length ? tokens[nextIndex] : null;
}

int? _parseInt(String? value) {
  if (value == null || !RegExp(r'^-?\d+$').hasMatch(value)) {
    return null;
  }
  return int.parse(value);
}
