import 'dart:convert';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Service class responsible for handling all HTTP communication 
/// between the Flutter frontend and the Python FastAPI backend.
class ApiService {
  
  /// Determines the accurate Base URL for network requests depending on the exact
  /// platform running the Flutter framework. This resolves localhost translation issues.
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8000';
    }
    // Android Physical Device target utilizing the specified local IP address
    if (Platform.isAndroid) {
      return 'http://192.168.254.118:8000'; 
    }
    // Desktop builds or iOS simulators fallback
    return 'http://localhost:8000'; 
  }

  /// Pings the backend to ensure connectivity before allowing user entry.
  Future<bool> checkServerHealth() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/')).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return true;
      }
      return false;
    } catch (e) {
      return false; // Connection forcibly refused or timed out
    }
  }

  /// Sends a POST request to Endpoint 1 (/predict) for single manual entries.
  /// 
  /// Serializes the [data] parameter containing the environmental features into JSON
  /// and expects a successful decoded map of predictions and recommendations.
  Future<Map<String, dynamic>> predict(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse('$baseUrl/predict'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      String errorMessage = 'Failed to fetch prediction metrics';
      try {
        final errorBody = jsonDecode(response.body);
        errorMessage = errorBody['detail'] ?? errorMessage;
      } catch (_) {
        errorMessage = '$errorMessage: ${response.statusCode}';
      }
      throw Exception(errorMessage);
    }
  }

  /// Sends a Multipart POST Request to Endpoint 2 (/upload_csv) for batch inference.
  ///
  /// Extracts the active file stream from the [file] object picked via file_picker
  /// and transmits it to the backend server.
  Future<List<dynamic>> uploadCsv(PlatformFile file) async {
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload_csv'));
    
    // Accommodate platform variances (Web stores arrays in bytes, local uses path)
    if (file.bytes != null) {
      request.files.add(http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name));
    } else if (file.path != null) {
      request.files.add(await http.MultipartFile.fromPath('file', file.path!));
    } else {
      throw Exception('Invalid file selection parameters.');
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      String errorMessage = 'Server failed to batch process CSV';
      try {
        final errorBody = jsonDecode(response.body);
        errorMessage = errorBody['detail'] ?? errorMessage;
      } catch (_) {
        errorMessage = '$errorMessage: ${response.statusCode}';
      }
      throw Exception(errorMessage);
    }
  }
}
