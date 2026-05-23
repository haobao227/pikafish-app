class BoardSquare {
  const BoardSquare(this.file, this.rank);

  const BoardSquare.from({required this.file, required this.rank});

  static const fileCount = 9;
  static const rankCount = 10;

  final int file;
  final int rank;

  bool get isInsideBoard {
    return file >= 0 && file < fileCount && rank >= 0 && rank < rankCount;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BoardSquare && file == other.file && rank == other.rank;
  }

  @override
  int get hashCode => Object.hash(file, rank);

  @override
  String toString() => 'BoardSquare(file: $file, rank: $rank)';
}
