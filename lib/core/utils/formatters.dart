abstract final class Formatters {
  static String formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Formats bytes per second into human-readable Mbps / KB/s.
  static String formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '0.0 Mbps';
    final bitsPerSec = bytesPerSec * 8;
    if (bitsPerSec >= 1000000) {
      return '${(bitsPerSec / 1000000).toStringAsFixed(1)} Mbps';
    }
    return '${(bitsPerSec / 1000).toStringAsFixed(0)} Kbps';
  }

  /// Formats total transferred bytes into KB / MB / GB.
  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
