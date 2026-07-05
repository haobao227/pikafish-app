import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/electronic_board_recognizer.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_classifier.dart';

Future<void> main(List<String> args) async {
  final options = _Options.parse(args);
  if (options == null) {
    stderr.writeln(
      'Usage: dart run tool/export_photo_training_crops.dart '
      '--input <raw_dir> --output <run_dir>',
    );
    exitCode = 64;
    return;
  }

  final inputDir = Directory(options.inputPath);
  if (!inputDir.existsSync()) {
    stderr.writeln('Input directory not found: ${options.inputPath}');
    exitCode = 66;
    return;
  }

  final outputDir = Directory(options.outputPath)..createSync(recursive: true);
  final patchRoot = Directory(
    '${outputDir.path}${Platform.pathSeparator}patches',
  )..createSync(recursive: true);
  final manifest = File(
    '${outputDir.path}${Platform.pathSeparator}manifest.csv',
  );
  final summary = File('${outputDir.path}${Platform.pathSeparator}summary.txt');
  final manifestLines = <List<String>>[
    [
      'source_file',
      'crop_file',
      'label',
      'display_file',
      'display_rank',
      'logical_file',
      'logical_rank',
      'red_at_top',
      'near_miss',
      'label_strategy',
    ],
  ];
  final summaryLines = <String>[];
  final labelCounts = <String, int>{};

  final files =
      inputDir.listSync().whereType<File>().where(_isImageFile).toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final classifier = _CapturingClassifier();
    try {
      await ElectronicBoardRecognizer(
        classifier: classifier,
      ).recognize(file.readAsBytesSync());
      final input = classifier.lastInput;
      if (input == null) {
        summaryLines.add('${_baseName(file.path)}\tERROR\tno classifier input');
        continue;
      }

      var exported = 0;
      var unresolved = 0;
      for (final detected in input.detectedPieces) {
        final logicalSquare = detected.logicalSquare(redAtTop: input.redAtTop);
        final piece = _startingPieceFor(detected.color, logicalSquare);
        final label = piece == null ? null : _labelFor(piece);
        if (label == null || detected.isNearMiss) {
          unresolved += 1;
          continue;
        }

        final labelDir = Directory(
          '${patchRoot.path}${Platform.pathSeparator}$label',
        )..createSync(recursive: true);
        final cropName =
            '${_safeStem(file.path)}_${logicalSquare.file}_${logicalSquare.rank}_$label.png';
        final cropFile = File(
          '${labelDir.path}${Platform.pathSeparator}$cropName',
        );
        cropFile.writeAsBytesSync(_encodePatch(detected.patch));
        exported += 1;
        labelCounts[label] = (labelCounts[label] ?? 0) + 1;
        manifestLines.add([
          _baseName(file.path),
          cropFile.path,
          label,
          '${detected.displayFile}',
          '${detected.displayRank}',
          '${logicalSquare.file}',
          '${logicalSquare.rank}',
          '${input.redAtTop}',
          '${detected.isNearMiss}',
          'starting_square',
        ]);
      }

      summaryLines.add(
        '${_baseName(file.path)}\tOK\tdetected=${input.detectedPieces.length}'
        '\texported=$exported\tunresolved=$unresolved\tredAtTop=${input.redAtTop}',
      );
    } on Object catch (error) {
      summaryLines.add('${_baseName(file.path)}\tERROR\t$error');
    }
  }

  manifest.writeAsStringSync(
    manifestLines.map((line) => line.map(_csv).join(',')).join('\n'),
    encoding: utf8,
  );

  summaryLines.add('');
  summaryLines.add('Label counts:');
  for (final entry
      in (labelCounts.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key)))) {
    summaryLines.add('${entry.key}\t${entry.value}');
  }
  summary.writeAsStringSync(summaryLines.join('\n'), encoding: utf8);

  stdout.writeln('Wrote ${manifest.path}');
  stdout.writeln('Wrote ${summary.path}');
}

class _CapturingClassifier extends PieceClassifier {
  PhotoPieceClassificationInput? lastInput;

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    lastInput = input;
    return const PhotoPieceClassification(pieces: [], unresolvedCount: 0);
  }
}

class _Options {
  const _Options({required this.inputPath, required this.outputPath});

  final String inputPath;
  final String outputPath;

  static _Options? parse(List<String> args) {
    String? inputPath;
    String? outputPath;
    for (var index = 0; index < args.length; index += 1) {
      final arg = args[index];
      if (arg == '--input' && index + 1 < args.length) {
        inputPath = args[index + 1];
        index += 1;
        continue;
      }
      if (arg == '--output' && index + 1 < args.length) {
        outputPath = args[index + 1];
        index += 1;
      }
    }
    if (inputPath == null || outputPath == null) {
      return null;
    }
    return _Options(inputPath: inputPath, outputPath: outputPath);
  }
}

bool _isImageFile(File file) {
  final lower = file.path.toLowerCase();
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp');
}

String _labelFor(Piece piece) {
  final color = piece.color == PieceColor.red ? 'red' : 'black';
  final role = switch (piece.role) {
    PieceRole.king => 'king',
    PieceRole.advisor => 'advisor',
    PieceRole.bishop => 'bishop',
    PieceRole.knight => 'knight',
    PieceRole.rook => 'rook',
    PieceRole.cannon => 'cannon',
    PieceRole.pawn => 'pawn',
  };
  return '${color}_$role';
}

Piece? _startingPieceFor(PieceColor color, BoardSquare square) {
  if (color == PieceColor.black) {
    if (square.rank == 0) {
      return switch (square.file) {
        0 || 8 => const Piece(PieceColor.black, PieceRole.rook),
        1 || 7 => const Piece(PieceColor.black, PieceRole.knight),
        2 || 6 => const Piece(PieceColor.black, PieceRole.bishop),
        3 || 5 => const Piece(PieceColor.black, PieceRole.advisor),
        4 => const Piece(PieceColor.black, PieceRole.king),
        _ => null,
      };
    }
    if (square.rank == 2 && (square.file == 1 || square.file == 7)) {
      return const Piece(PieceColor.black, PieceRole.cannon);
    }
    if (square.rank == 3 && square.file.isEven) {
      return const Piece(PieceColor.black, PieceRole.pawn);
    }
    return null;
  }

  if (square.rank == 9) {
    return switch (square.file) {
      0 || 8 => const Piece(PieceColor.red, PieceRole.rook),
      1 || 7 => const Piece(PieceColor.red, PieceRole.knight),
      2 || 6 => const Piece(PieceColor.red, PieceRole.bishop),
      3 || 5 => const Piece(PieceColor.red, PieceRole.advisor),
      4 => const Piece(PieceColor.red, PieceRole.king),
      _ => null,
    };
  }
  if (square.rank == 7 && (square.file == 1 || square.file == 7)) {
    return const Piece(PieceColor.red, PieceRole.cannon);
  }
  if (square.rank == 6 && square.file.isEven) {
    return const Piece(PieceColor.red, PieceRole.pawn);
  }
  return null;
}

List<int> _encodePatch(PhotoPiecePatch patch) {
  final image = img.Image(width: patch.width, height: patch.height);
  var byteIndex = 0;
  for (var y = 0; y < patch.height; y += 1) {
    for (var x = 0; x < patch.width; x += 1) {
      image.setPixelRgb(
        x,
        y,
        patch.rgbBytes[byteIndex],
        patch.rgbBytes[byteIndex + 1],
        patch.rgbBytes[byteIndex + 2],
      );
      byteIndex += 3;
    }
  }
  return img.encodePng(image);
}

String _csv(String value) {
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

String _baseName(String path) {
  return path.split(RegExp(r'[\\/]')).last;
}

String _safeStem(String path) {
  final fileName = _baseName(path);
  final dot = fileName.lastIndexOf('.');
  final stem = dot <= 0 ? fileName : fileName.substring(0, dot);
  return stem.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
}
