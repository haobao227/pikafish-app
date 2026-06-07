enum RecordCollection {
  saved,
  history;

  String get directoryName {
    return switch (this) {
      RecordCollection.saved => 'saved',
      RecordCollection.history => 'history',
    };
  }
}
