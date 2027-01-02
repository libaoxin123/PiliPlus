import 'package:PiliPlus/pages/batch_download/batch_download_service.dart';
import 'package:PiliPlus/pages/batch_download/batch_task.dart';
import 'package:PiliPlus/utils/ffmpeg_probe.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:material_ui/material_ui.dart';

/// 批量下载页：素材取「稍后再看」，勾选后按选定形态逐个下载。
class BatchDownloadPage extends StatefulWidget {
  const BatchDownloadPage({super.key});

  @override
  State<BatchDownloadPage> createState() => _BatchDownloadPageState();
}

class _BatchDownloadPageState extends State<BatchDownloadPage> {
  final List<BatchTask> _tasks = <BatchTask>[];
  BatchOutput _output = BatchOutput.mp4;
  String? _ffmpeg;
  bool _loading = true;
  bool _running = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _ffmpeg = await FfmpegProbe.locate();
    if (_ffmpeg == null) {
      // 没 ffmpeg 就只能分轨，直接把选项落到那儿，别让人白等
      _output = BatchOutput.separate;
    }
    try {
      final tasks = await BatchDownloadService.loadLater();
      _tasks
        ..clear()
        ..addAll(tasks);
      if (tasks.isEmpty) _error = '稍后再看里没有可下载的 UGC 视频';
    } catch (e) {
      _error = '读取稍后再看失败：$e';
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  int get _selectedCount => _tasks.where((task) => task.selected).length;

  Future<void> _start() async {
    final pending = _tasks
        .where((task) => task.selected && task.state != BatchState.done)
        .toList();
    if (pending.isEmpty) return;
    setState(() => _running = true);
    for (final task in pending) {
      if (!mounted) return;
      await BatchDownloadService.run(
        task,
        output: _output,
        ffmpeg: _ffmpeg,
        onProgress: (value) {
          if (!mounted) return;
          setState(() => task.progress = value);
        },
      );
      if (mounted) setState(() {});
    }
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('批量下载稍后再看'),
        actions: [
          IconButton(
            tooltip: '输出目录',
            onPressed: () => _showTip('输出到：$downloadPath'),
            icon: const Icon(Icons.folder_open),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _Header(
                  theme: theme,
                  ffmpegAvailable: _ffmpeg != null,
                  count: _tasks.length,
                  selected: _selectedCount,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: SegmentedButton<BatchOutput>(
                    segments: [
                      for (final output in BatchOutput.values)
                        ButtonSegment<BatchOutput>(
                          value: output,
                          label: Text(output.label),
                        ),
                    ],
                    selected: {_output},
                    showSelectedIcon: false,
                    onSelectionChanged: _running
                        ? null
                        : (value) => setState(() => _output = value.first),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: _tasks.length,
                    itemBuilder: (context, index) {
                      final task = _tasks[index];
                      return _TaskTile(
                        task: task,
                        onToggle: _running
                            ? null
                            : (value) => setState(() => task.selected = value),
                      );
                    },
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _running || _selectedCount == 0 ? null : _start,
                  child: Text(
                    _running
                        ? '下载中…'
                        : '开始下载 $_selectedCount 个（${_output.label}）',
                  ),
                ),
              ),
            ),
    );
  }

  void _showTip(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.theme,
    required this.ffmpegAvailable,
    required this.count,
    required this.selected,
  });

  final ThemeData theme;
  final bool ffmpegAvailable;
  final int count;
  final int selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '共 $count 条，已选 $selected 条',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            ffmpegAvailable
                ? '已找到系统 ffmpeg，可合成 MP4 / MKV（-c copy，不重新编码）'
                : '未找到系统 ffmpeg，只能保留分轨 .m4s；装好 ffmpeg 后重启即可合成',
            style: theme.textTheme.bodySmall?.copyWith(
              color: ffmpegAvailable
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.onToggle});

  final BatchTask task;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (task.state) {
      BatchState.failed => theme.colorScheme.error,
      BatchState.done => theme.colorScheme.primary,
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return CheckboxListTile(
      value: task.selected,
      onChanged: onToggle == null ? null : (value) => onToggle!(value ?? false),
      title: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                task.state.label,
                style: theme.textTheme.bodySmall?.copyWith(color: color),
              ),
              if (task.message != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.message!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: color),
                  ),
                ),
              ],
            ],
          ),
          if (task.state == BatchState.running)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(value: task.progress),
            ),
          if (task.outputPath != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                task.outputPath!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}
