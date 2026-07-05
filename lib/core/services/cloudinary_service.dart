import 'dart:convert';

import 'package:http/http.dart' as http;

class CloudinaryException implements Exception {
  final String message;
  final int? statusCode;

  CloudinaryException(this.message, {this.statusCode});

  @override
  String toString() => 'CloudinaryException($statusCode): $message';
}

class CloudinaryUploadResult {
  final String secureUrl;
  final String publicId;

  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
  });
}

/// Uploads images to Cloudinary using an unsigned upload preset.
class CloudinaryService {
  static const String _cloudName = 'imxsevn1';
  static const String _uploadPreset = 'KoshVio';

  final http.Client _client;

  CloudinaryService({http.Client? client}) : _client = client ?? http.Client();

  Uri get _uploadUri =>
      Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');

  Future<CloudinaryUploadResult> uploadImage(
    String filePath, {
    String? folder,
    String? fileName,
  }) async {
    final request = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = _uploadPreset
      ..files.add(
        await http.MultipartFile.fromPath('file', filePath, filename: fileName),
      );
    if (folder != null) {
      request.fields['folder'] = folder;
    }

    final http.StreamedResponse response;
    final String body;
    try {
      response = await _client.send(request);
      body = await response.stream.bytesToString();
    } catch (e) {
      throw CloudinaryException('Upload failed: $e');
    }

    if (response.statusCode != 200) {
      throw CloudinaryException(
        'Upload failed: $body',
        statusCode: response.statusCode,
      );
    }

    final data = jsonDecode(body) as Map<String, dynamic>;
    final secureUrl = data['secure_url'] as String?;
    final publicId = data['public_id'] as String?;
    if (secureUrl == null || publicId == null) {
      throw CloudinaryException('Upload succeeded but response was invalid.');
    }

    return CloudinaryUploadResult(secureUrl: secureUrl, publicId: publicId);
  }
}
