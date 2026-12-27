String formatByteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1000) return '${kilobytes.round()} KB';
  final megabytes = kilobytes / 1024;
  if (megabytes < 1000) return '${megabytes.toStringAsFixed(1)} MB';
  return '${(megabytes / 1024).toStringAsFixed(1)} GB';
}
