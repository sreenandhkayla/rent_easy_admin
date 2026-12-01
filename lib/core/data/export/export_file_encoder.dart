import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../resources/images/app_images.dart';
import '../../resources/strings/app_strings.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_formatters.dart';
import 'export_document.dart';

typedef AssetLoader = Future<ByteData> Function(String path);

class ExportFileEncoder {
  ExportFileEncoder({AssetLoader? loadAsset})
    : _loadAsset = loadAsset ?? rootBundle.load;

  static const String _sheetName = 'Report';
  static const String _csvBom = '﻿';
  static const String _formulaPrefixes = '=+-@\t\r';
  static const double _firstColumnWidth = 40;
  static const double _otherColumnWidth = 24;
  static const double _pdfMargin = 36;
  static const double _pdfTitleSize = 18;
  static const double _pdfSectionSize = 12;
  static const double _pdfBodySize = 9;
  static const double _pdfBorderWidth = 0.5;

  final AssetLoader _loadAsset;

  Future<Uint8List> encode(ExportDocument document, ExportFileFormat format) =>
      switch (format) {
        ExportFileFormat.csv => Future.value(_csv(document)),
        ExportFileFormat.xlsx => Future.value(_xlsx(document)),
        ExportFileFormat.pdf => _pdf(document),
      };

  List<_Line> _lines(ExportDocument document) => [
    _Line([document.title], isBold: true),
    for (final (String label, String value) in document.details)
      _Line([label, value]),
    for (final ExportSection section in document.sections) ...[
      const _Line([]),
      _Line([section.title], isBold: true),
      _Line(section.header, isBold: true),
      for (final List<Object> row in section.rows) _Line(row),
    ],
  ];

  Uint8List _csv(ExportDocument document) {
    final String text = [
      for (final _Line line in _lines(document))
        line.cells.map(_csvCell).join(','),
    ].join('\r\n');
    return Uint8List.fromList(utf8.encode('$_csvBom$text\r\n'));
  }

  String _csvCell(Object cell) {
    String text = cell.toString();
    if (cell is String &&
        text.isNotEmpty &&
        _formulaPrefixes.contains(text[0])) {
      text = "'$text";
    }
    final bool needsQuotes =
        text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r');
    return needsQuotes ? '"${text.replaceAll('"', '""')}"' : text;
  }

  Uint8List _xlsx(ExportDocument document) {
    final List<_Line> lines = _lines(document);
    final int columns = lines.fold(
      1,
      (most, line) => line.cells.length > most ? line.cells.length : most,
    );
    final StringBuffer rows = StringBuffer();
    for (int r = 0; r < lines.length; r++) {
      final _Line line = lines[r];
      if (line.cells.isEmpty) continue;
      rows.write('<row r="${r + 1}">');
      for (int c = 0; c < line.cells.length; c++) {
        final Object cell = line.cells[c];
        final String ref = '${_column(c)}${r + 1}';
        final String style = line.isBold ? ' s="1"' : '';
        if (cell is num) {
          rows.write('<c r="$ref"$style><v>$cell</v></c>');
        } else {
          rows.write(
            '<c r="$ref"$style t="inlineStr"><is><t xml:space="preserve">'
            '${_xml(cell.toString())}</t></is></c>',
          );
        }
      }
      rows.write('</row>');
    }
    final String sheet =
        '$_xmlHeader<worksheet xmlns="$_mainNs"><cols>'
        '<col min="1" max="1" width="$_firstColumnWidth" customWidth="1"/>'
        '${columns > 1 ? '<col min="2" max="$columns" width="$_otherColumnWidth" customWidth="1"/>' : ''}'
        '</cols><sheetData>$rows</sheetData></worksheet>';
    final Archive archive = Archive()
      ..addFile(ArchiveFile.string('[Content_Types].xml', _contentTypes))
      ..addFile(ArchiveFile.string('_rels/.rels', _rootRels))
      ..addFile(ArchiveFile.string('xl/workbook.xml', _workbook))
      ..addFile(ArchiveFile.string('xl/_rels/workbook.xml.rels', _workbookRels))
      ..addFile(ArchiveFile.string('xl/styles.xml', _styles))
      ..addFile(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet));
    return ZipEncoder().encodeBytes(archive);
  }

  String _column(int index) {
    String name = '';
    int value = index + 1;
    while (value > 0) {
      final int remainder = (value - 1) % 26;
      name = String.fromCharCode(65 + remainder) + name;
      value = (value - 1) ~/ 26;
    }
    return name;
  }

  String _xml(String text) => text
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  Future<Uint8List> _pdf(ExportDocument document) async {
    final (ByteData regular, ByteData semiBold) = await (
      _loadAsset(AppImages.poppinsRegularFont),
      _loadAsset(AppImages.poppinsSemiBoldFont),
    ).wait;
    final PdfColor ink = _pdfColor(AppColors.textPrimary);
    final PdfColor secondary = _pdfColor(AppColors.textSecondary);
    final PdfColor border = _pdfColor(AppColors.border);
    final PdfColor headerFill = _pdfColor(AppColors.contentBackground);
    final pw.TextStyle body = pw.TextStyle(fontSize: _pdfBodySize, color: ink);
    final pw.TextStyle bold = body.copyWith(fontWeight: pw.FontWeight.bold);
    final pw.TextStyle meta = body.copyWith(color: secondary);
    final pw.Document pdf = pw.Document(
      title: document.title,
      theme: pw.ThemeData.withFont(
        base: pw.Font.ttf(regular),
        bold: pw.Font.ttf(semiBold),
      ),
    );
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(_pdfMargin),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            AppStrings.pageOf(context.pageNumber, context.pagesCount),
            style: meta,
          ),
        ),
        build: (context) => [
          pw.Text(
            document.title,
            style: bold.copyWith(fontSize: _pdfTitleSize),
          ),
          pw.SizedBox(height: 10),
          for (final (String label, String value) in document.details)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(text: '$label: ', style: bold),
                    pw.TextSpan(text: value, style: meta),
                  ],
                ),
              ),
            ),
          for (final ExportSection section in document.sections) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              section.title,
              style: bold.copyWith(fontSize: _pdfSectionSize),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: section.header,
              data: [
                for (final List<Object> row in section.rows)
                  [for (final Object cell in row) _pdfCell(cell)],
              ],
              border: pw.TableBorder.all(color: border, width: _pdfBorderWidth),
              headerStyle: bold,
              cellStyle: body,
              headerDecoration: pw.BoxDecoration(color: headerFill),
              headerAlignment: pw.Alignment.centerLeft,
              cellAlignment: pw.Alignment.centerLeft,
              headerAlignments: _numberAlignments(section.header.length),
              cellAlignments: _numberAlignments(section.header.length),
            ),
          ],
        ],
      ),
    );
    return pdf.save();
  }

  Map<int, pw.Alignment> _numberAlignments(int columns) => {
    for (int i = 1; i < columns; i++) i: pw.Alignment.centerRight,
  };

  String _pdfCell(Object cell) =>
      cell is int ? AppFormatters.number(cell) : cell.toString();

  PdfColor _pdfColor(Color color) => PdfColor.fromInt(color.toARGB32());

  static const String _xmlHeader =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  static const String _mainNs =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const String _relNs =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const String _packageRelNs =
      'http://schemas.openxmlformats.org/package/2006/relationships';

  static const String _contentTypes =
      '$_xmlHeader<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  static const String _rootRels =
      '$_xmlHeader<Relationships xmlns="$_packageRelNs">'
      '<Relationship Id="rId1" Type="$_relNs/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static const String _workbook =
      '$_xmlHeader<workbook xmlns="$_mainNs" xmlns:r="$_relNs"><sheets>'
      '<sheet name="$_sheetName" sheetId="1" r:id="rId1"/>'
      '</sheets></workbook>';

  static const String _workbookRels =
      '$_xmlHeader<Relationships xmlns="$_packageRelNs">'
      '<Relationship Id="rId1" Type="$_relNs/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="$_relNs/styles" Target="styles.xml"/>'
      '</Relationships>';

  static const String _styles =
      '$_xmlHeader<styleSheet xmlns="$_mainNs">'
      '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>'
      '</styleSheet>';
}

class _Line {
  const _Line(this.cells, {this.isBold = false});

  final List<Object> cells;
  final bool isBold;
}
