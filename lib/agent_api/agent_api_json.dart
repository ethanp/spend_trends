import 'dart:convert';

import 'package:ethan_utils/ethan_utils.dart';

import 'package:shelf/shelf.dart';

const _jsonHeaders = {'Content-Type': 'application/json'};

Response jsonOk(Object body) =>
    Response.ok(jsonEncode(body), headers: _jsonHeaders);

Response jsonError(String message, {required int status}) => Response(
  status,
  body: jsonEncode({'error': message}),
  headers: _jsonHeaders,
);

extension AgentApiRequestBody on Request {
  Future<Map<String, dynamic>> readJsonObject() async {
    final bodyText = await readAsString();
    if (bodyText.trim().isEmpty) return {};
    final decoded = jsonDecode(bodyText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Body must be a JSON object.');
    }
    return decoded;
  }
}

extension AgentApiJsonFields on Map<String, dynamic> {
  String requiredString(String key) {
    final fieldValue = this[key];
    if (fieldValue is! String || fieldValue.trim().isEmpty) {
      throw ArgumentError('"$key" is required.');
    }
    return fieldValue.trim();
  }

  List<String> requiredStringList(String key) {
    final fieldValue = this[key];
    if (fieldValue is! List || fieldValue.isEmpty) {
      throw ArgumentError('"$key" must be a non-empty list of ids.');
    }
    return fieldValue.mapL((element) => element as String);
  }
}
