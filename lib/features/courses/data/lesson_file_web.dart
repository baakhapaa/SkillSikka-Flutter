import 'package:dio/dio.dart';

Future<int> lessonFileLength(String path) async =>
    throw UnsupportedError('This platform uploads a lesson from its bytes.');

MultipartFile lessonFileChunk(
  String path,
  String fileName,
  int start,
  int end,
) {
  throw UnsupportedError('This platform uploads a lesson from its bytes.');
}
