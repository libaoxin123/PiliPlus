/// 批量下载的输出形态。
enum BatchOutput {
  mp4('MP4'),
  mkv('MKV'),
  separate('仅分轨');

  const BatchOutput(this.label);

  final String label;

  /// 需要调用 ffmpeg 合并的形态。
  bool get needsMerge => this != BatchOutput.separate;
}

enum BatchState {
  waiting,
  running,
  done,
  failed;

  String get label => switch (this) {
    BatchState.waiting => '等待',
    BatchState.running => '下载中',
    BatchState.done => '完成',
    BatchState.failed => '失败',
  };
}

/// 一条待下载的视频。
class BatchTask {
  BatchTask({
    required this.bvid,
    required this.cid,
    required this.aid,
    required this.title,
  });

  final String bvid;
  final int cid;
  final int aid;
  final String title;

  bool selected = true;
  BatchState state = BatchState.waiting;
  double progress = 0;
  String? message;
  String? outputPath;
}
