enum ExportFileFormat {
  csv('csv', 'text/csv'),
  xlsx(
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ),
  pdf('pdf', 'application/pdf');

  const ExportFileFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;
}

class ExportSection {
  const ExportSection({
    required this.title,
    required this.header,
    required this.rows,
  });

  final String title;
  final List<String> header;
  final List<List<Object>> rows;
}

class ExportDocument {
  const ExportDocument({
    required this.title,
    required this.details,
    required this.sections,
  });

  final String title;
  final List<(String, String)> details;
  final List<ExportSection> sections;
}

class ExportFile {
  const ExportFile({
    required this.name,
    required this.bytes,
    required this.format,
  });

  final String name;
  final List<int> bytes;
  final ExportFileFormat format;
}
