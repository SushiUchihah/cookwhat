import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:cookwhat/config.dart';
import 'package:cookwhat/session.dart';

/// Error with a message the server sent (e.g. "Admins only", "Username already used").
class ApiError implements Exception {
  final int status;
  final String message;
  ApiError(this.status, this.message);
  @override
  String toString() => message;
}

/// Calls the API with the login token and returns the decoded JSON.
/// CRUD: GET = read, POST = create, PUT = update, DELETE = delete.
/// Throws [ApiError] with the server's message when something goes wrong.
Future<dynamic> api(String method, String path, {Object? body}) async {
  final url = Uri.parse('$baseUrl$path');
  final headers = authHeaders(); // Content-Type + "Authorization: Bearer <token>"
  final data = body == null ? null : jsonEncode(body);
  final Future<http.Response> call = switch (method) {
    'GET' => http.get(url, headers: headers),
    'POST' => http.post(url, headers: headers, body: data),
    'PUT' => http.put(url, headers: headers, body: data),
    'DELETE' => http.delete(url, headers: headers, body: data),
    _ => throw ArgumentError('Unknown method $method'),
  };
  final http.Response res;
  try {
    res = await call.timeout(const Duration(seconds: 20));
  } catch (_) {
    throw ApiError(0, 'Cannot reach the server');
  }
  return _decode(res);
}

/// Turns the server's answer into JSON, or throws ApiError with its message.
dynamic _decode(http.Response res) {
  dynamic data;
  try {
    data = res.body.isEmpty ? null : json.decode(res.body);
  } catch (_) {
    data = null;
  }
  if (res.statusCode >= 400) {
    final msg = data is Map ? (data['error'] ?? data['message']) : null;
    throw ApiError(res.statusCode, '${msg ?? 'Error ${res.statusCode}'}');
  }
  return data;
}

/// Uploads a picked photo and returns its URL (/uploads/... locally, https://... on Vercel).
/// Reads the photo's bytes (not a file path), so it works on phones AND in web browsers.
Future<String> uploadPhoto(XFile file) async {
  var name = file.name.isEmpty ? 'photo.jpg' : file.name;
  if (!RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(name)) name = '$name.jpg';
  final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload'))
    ..headers.addAll(authHeaders(json: false))
    ..files.add(http.MultipartFile.fromBytes('photo', await file.readAsBytes(), filename: name));
  final http.Response res;
  try {
    res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 40)));
  } catch (_) {
    throw ApiError(0, 'Cannot reach the server');
  }
  final data = jsonDecode(res.body);
  if (res.statusCode != 200 || data['url'] == null) {
    throw ApiError(res.statusCode, '${data['error'] ?? 'Upload failed'}');
  }
  return data['url'];
}
