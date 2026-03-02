import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

class StorageServices {
  CloudFunctionsService get _cloudFunctionsService =>
      Get.find<CloudFunctionsService>();

  String _contentTypeFromExtension(String? extension) {
    switch ((extension ?? '').toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<Uint8List> _readPlatformFileBytes(PlatformFile file) async {
    if (file.bytes != null && file.bytes!.isNotEmpty) {
      return file.bytes!;
    }

    if (file.path != null && file.path!.isNotEmpty) {
      return XFile(file.path!).readAsBytes();
    }

    throw Exception('File has no bytes or path. Cannot upload.');
  }

  Future<String> uploadImage(XFile imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('Selected image is empty');
      }

      final storagePath =
          'uploads/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _cloudFunctionsService.uploadStorageObject(
        path: storagePath,
        bytes: bytes,
        contentType: 'image/jpeg',
      );

      print('Upload successful!');
      return storagePath;
    } catch (e) {
      print('Upload failed: $e');
      rethrow;
    }
  }

  Future<Event> loadImage(Event event) async {
    try {
      final path = event.coverImageUrl;
      if (path == null || path.isEmpty) {
        return event;
      }

      event.coverImageDownloadUrl =
          await _cloudFunctionsService.getStorageDownloadUrl(path);
      print('image loaded for event ${event.eventId}');
      print(' url: ${event.coverImageDownloadUrl}');
    } catch (e) {
      print('Image loading failed: $e');
    }
    return event;
  }

  Future<String?> loadImageURL(String? path) async {
    if (path == null || path.isEmpty) return null;

    try {
      return await _cloudFunctionsService.getStorageDownloadUrl(path);
    } catch (e) {
      print('Image loading failed: $e');
      return null;
    }
  }

  /// Uploads an invitation letter file (PDF or image).
  ///
  /// Parameters:
  /// - [file]: The PlatformFile from file picker
  /// - [eventId]: The event ID to organize files
  ///
  /// Returns a map with `path` and `downloadUrl`.
  Future<Map<String, String>> uploadInvitationLetter(
    PlatformFile file,
    String eventId,
  ) async {
    try {
      final bytes = await _readPlatformFileBytes(file);
      final contentType = _contentTypeFromExtension(file.extension);

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath =
          'invitation_letters/$eventId/${timestamp}_${file.name}';

      final upload = await _cloudFunctionsService.uploadStorageObject(
        path: storagePath,
        bytes: bytes,
        contentType: contentType,
      );

      final downloadUrl = upload['downloadUrl']?.toString();
      if (downloadUrl == null || downloadUrl.isEmpty) {
        throw Exception('Cloud function did not return download URL');
      }

      print('Invitation letter uploaded successfully');
      print('Path: $storagePath');
      print('Download URL: $downloadUrl');

      return {
        'path': storagePath,
        'downloadUrl': downloadUrl,
      };
    } catch (e) {
      print('Failed to upload invitation letter: $e');
      rethrow;
    }
  }

  /// Deletes an invitation letter file.
  Future<bool> deleteInvitationLetter(String path) async {
    try {
      if (path.isEmpty) {
        print('No path provided for deletion');
        return false;
      }

      final deleted = await _cloudFunctionsService.deleteStorageObject(path);
      if (deleted) {
        print('Invitation letter deleted successfully: $path');
      } else {
        print('Failed to delete invitation letter: $path');
      }
      return deleted;
    } catch (e) {
      print('Failed to delete invitation letter: $e');
      return false;
    }
  }

  /// Uploads a message attachment (image or PDF).
  ///
  /// Parameters:
  /// - [file]: The PlatformFile from file picker
  /// - [eventId]: The event ID to organize files
  /// - [messageId]: The message ID to organize files
  ///
  /// Returns a map with `path` and `downloadUrl`.
  Future<Map<String, String>> uploadMessageAttachment(
    PlatformFile file,
    String eventId,
    String messageId,
  ) async {
    try {
      final bytes = await _readPlatformFileBytes(file);
      final contentType = _contentTypeFromExtension(file.extension);

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath =
          'message_attachments/$eventId/$messageId/${timestamp}_${file.name}';

      final upload = await _cloudFunctionsService.uploadStorageObject(
        path: storagePath,
        bytes: bytes,
        contentType: contentType,
      );

      final downloadUrl = upload['downloadUrl']?.toString();
      if (downloadUrl == null || downloadUrl.isEmpty) {
        throw Exception('Cloud function did not return download URL');
      }

      print('Message attachment uploaded successfully');
      print('Path: $storagePath');
      print('Download URL: $downloadUrl');

      return {
        'path': storagePath,
        'downloadUrl': downloadUrl,
      };
    } catch (e) {
      print('Failed to upload message attachment: $e');
      rethrow;
    }
  }

  /// Loads the download URL for a message attachment.
  Future<String?> loadMessageAttachmentURL(String? path) async {
    if (path == null || path.isEmpty) {
      print('No path provided for loading attachment');
      return null;
    }

    try {
      final downloadUrl =
          await _cloudFunctionsService.getStorageDownloadUrl(path);
      print('Message attachment URL loaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Failed to load message attachment URL: $e');
      return null;
    }
  }

  /// Deletes a message attachment file.
  Future<bool> deleteMessageAttachment(String path) async {
    try {
      if (path.isEmpty) {
        print('No path provided for deletion');
        return false;
      }

      final deleted = await _cloudFunctionsService.deleteStorageObject(path);
      if (deleted) {
        print('Message attachment deleted successfully: $path');
      } else {
        print('Failed to delete message attachment: $path');
      }
      return deleted;
    } catch (e) {
      print('Failed to delete message attachment: $e');
      return false;
    }
  }

  /// Uploads multiple message attachments at once.
  Future<List<Map<String, String>>> uploadMultipleAttachments(
    List<PlatformFile> files,
    String eventId,
    String messageId,
  ) async {
    final results = <Map<String, String>>[];

    try {
      for (final file in files) {
        final result = await uploadMessageAttachment(file, eventId, messageId);
        results.add(result);
      }

      print('All ${files.length} attachments uploaded successfully');
      return results;
    } catch (e) {
      print('Failed to upload multiple attachments: $e');
      for (final result in results) {
        await deleteMessageAttachment(result['path']!);
      }
      rethrow;
    }
  }
}
