import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ReportPhotoSelection {
  const ReportPhotoSelection({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

abstract interface class ReportPhotoPicker {
  Future<ReportPhotoSelection?> pickImage();
}

class DeviceReportPhotoPicker implements ReportPhotoPicker {
  DeviceReportPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ReportPhotoSelection?> pickImage() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (file == null) return null;
    return ReportPhotoSelection(bytes: await file.readAsBytes(), name: file.name);
  }
}

typedef ReportEventTimePicker = Future<DateTime?> Function(BuildContext context, DateTime? current);

Future<DateTime?> pickReportEventTime(BuildContext context, DateTime? current) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context, initialDate: current ?? now, firstDate: DateTime(now.year - 2), lastDate: now,
    helpText: 'Pilih tanggal kejadian',
  );
  if (!context.mounted || date == null) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current ?? now), helpText: 'Pilih waktu kejadian (WIB)');
  if (!context.mounted || time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
