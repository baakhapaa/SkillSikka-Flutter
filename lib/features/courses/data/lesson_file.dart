import 'dart:io';

import 'package:dio/dio.dart';

Future<int> lessonFileLength(String path) => File(path).length();

MultipartFile lessonFileChunk(
  String path,
  String fileName,
  int start,
  int end,
) {
  return MultipartFile.fromStream(
    () => File(path).openRead(start, end),
    end - start,
    filename: fileName,
  );
}
