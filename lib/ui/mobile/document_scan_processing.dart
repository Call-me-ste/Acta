part of 'document_scan_page.dart';

Future<String?> scanNoteDocument(BuildContext context) async {
  final work =
      await (await getTemporaryDirectory()).createTemp('planner-crop-');
  try {
    if (!context.mounted) return null;
    return await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => _DocumentScanPage(work: work),
    ));
  } finally {
    await work.delete(recursive: true);
  }
}

Future<PreparedScan> _prepare(String source, String target) =>
    Isolate.run(() => prepareScanPhoto(source, target));

Future<void> _render(String source, String target,
        List<math.Point<double>> corners, bool monochrome) =>
    Isolate.run(() => renderDocumentScan(source, target, corners, monochrome));

Future<void> _renderGuide(String source, String target) =>
    Isolate.run(() => renderMonochromeGuide(source, target));

Future<String?> _selectPhoto() async {
  const picker = MethodChannel('planner/shared_files');
  final options = await picker.invokeListMethod<Map>(
    'pick',
    {'pdf': false, 'single': true, 'scanPhoto': true},
  );
  return options == null || options.isEmpty
      ? null
      : options.single['path'] as String;
}

typedef _ScanPage = ({
  String source,
  Size size,
  File preview,
  List<math.Point<double>> corners,
  bool monochrome,
  bool detected,
});
