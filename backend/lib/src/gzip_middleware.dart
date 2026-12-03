import 'dart:io';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';

/// Compresses responses for clients that accept gzip. A late game state is
/// ~180 KB and a live war fetches one per move. The server's `autoCompress`
/// does not help: shelf sets a content length, which switches it off.
Middleware gzipResponses() => (inner) => (request) async {
      final response = await inner(request);
      final accepts = request.headers['accept-encoding'] ?? '';
      if (!accepts.contains('gzip')) return response;
      final bytes = await response
          .read()
          .fold(BytesBuilder(copy: false), (b, chunk) => b..add(chunk));
      return response.change(
        headers: {'content-encoding': 'gzip', 'vary': 'accept-encoding'},
        body: gzip.encode(bytes.takeBytes()),
      );
    };
