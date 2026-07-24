import 'dart:async';

import 'package:http/http.dart' as http;

typedef UploadProgressCallback = void Function(int sentBytes, int totalBytes);

class ProgressMultipartRequest extends http.MultipartRequest {
  ProgressMultipartRequest(super.method, super.url, {this.onProgress});

  final UploadProgressCallback? onProgress;

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    final totalBytes = contentLength;

    int sentBytes = 0;

    final stream = byteStream.transform(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (data, sink) {
          sentBytes += data.length;

          onProgress?.call(sentBytes, totalBytes);

          sink.add(data);
        },
      ),
    );

    return http.ByteStream(stream);
  }
}
