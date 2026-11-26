enum VpnConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

class TrafficSample {
  const TrafficSample({required this.downloadBps, required this.uploadBps});

  final double downloadBps;
  final double uploadBps;
}

class VpnStats {
  const VpnStats({
    this.downloadBps = 0,
    this.uploadBps = 0,
    this.totalDownloadBytes = 0,
    this.totalUploadBytes = 0,
    this.connectedDuration = Duration.zero,
  });

  final double downloadBps;
  final double uploadBps;
  final int totalDownloadBytes;
  final int totalUploadBytes;
  final Duration connectedDuration;

  int get totalBytes => totalDownloadBytes + totalUploadBytes;

  VpnStats copyWith({
    double? downloadBps,
    double? uploadBps,
    int? totalDownloadBytes,
    int? totalUploadBytes,
    Duration? connectedDuration,
  }) {
    return VpnStats(
      downloadBps: downloadBps ?? this.downloadBps,
      uploadBps: uploadBps ?? this.uploadBps,
      totalDownloadBytes: totalDownloadBytes ?? this.totalDownloadBytes,
      totalUploadBytes: totalUploadBytes ?? this.totalUploadBytes,
      connectedDuration: connectedDuration ?? this.connectedDuration,
    );
  }
}
