import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/incident_report_draft.dart';
import 'incident_report_controller.dart';

class FileIncidentDraftAutosaveStore implements IncidentDraftAutosaveStore {
  FileIncidentDraftAutosaveStore._(this._file, this._draft);

  static Future<FileIncidentDraftAutosaveStore> open({
    String fileName = 'incident-report-draft.v1.json',
  }) async {
    final directory = await _draftDirectory();
    if (!directory.existsSync()) directory.createSync(recursive: true);
    final file = File(p.join(directory.path, fileName));
    return FileIncidentDraftAutosaveStore._(file, _readDraft(file));
  }

  final File _file;
  IncidentReportDraft? _draft;

  @override
  IncidentReportDraft? restoreDraft() => _draft;

  @override
  void saveDraft(IncidentReportDraft draft) {
    _draft = draft;
    _file.writeAsStringSync(jsonEncode(draft.toJson()), flush: true);
  }

  @override
  void clearDraft() {
    _draft = null;
    if (_file.existsSync()) _file.deleteSync();
  }

  static IncidentReportDraft? _readDraft(File file) {
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map<String, Object?>) {
        return IncidentReportDraft.fromJson(decoded);
      }
      if (decoded is Map) {
        return IncidentReportDraft.fromJson(Map<String, Object?>.from(decoded));
      }
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
    return null;
  }

  static Future<Directory> _draftDirectory() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      return Directory(p.join(directory.path, 'drafts'));
    } on Object {
      return Directory(p.join(Directory.systemTemp.path, 'rescuemesh-drafts'));
    }
  }
}
