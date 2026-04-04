// lib/services/firebase_service.dart
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:my_cross_app/models/section_form_models.dart';
import 'package:my_cross_app/core/utils/error_handler.dart';
import 'package:my_cross_app/core/utils/input_validator.dart';

/// Firebase Storage ?…ë¡œ???¤ë¥˜ (Secure Context ë¬¸ì œ)
class SecureContextException implements Exception {
  final String message;
  SecureContextException(this.message);

  @override
  String toString() => message;
}

class FirebaseService {
  final _fs = FirebaseFirestore.instance;
  final _st = FirebaseStorage.instance;

  FirebaseService() {
    // Firestore ?¤ì •?€ Flutter?ì„œ ?ë™?¼ë¡œ ì²˜ë¦¬??
    debugPrint('?”¥ FirebaseService ì´ˆê¸°???„ë£Œ');
  }

  /// ë¬¸í™”? ì‚° ?¬ì§„ ?…ë¡œ??(?„í™©/ì¡°ì‚¬ ê³µìš©)
  /// folder: 'photos' | 'damage_surveys'
  Future<String> uploadImage({
    required String heritageId,
    required String folder,
    required Uint8List bytes,
  }) async {
    // ?…ë ¥ ê²€ì¦?(InputValidator ?¬ìš©)
    final heritageIdError = InputValidator.validateHeritageId(heritageId);
    if (heritageIdError != null) {
      throw ArgumentError(heritageIdError);
    }
    final folderError = InputValidator.validateFolder(folder);
    if (folderError != null) {
      throw ArgumentError(folderError);
    }
    final imageSizeError = InputValidator.validateImageSize(bytes, maxSizeMB: 10);
    if (imageSizeError != null) {
      throw ArgumentError(imageSizeError);
    }

    try {
      if (kIsWeb) {
        debugPrint('?Œ ???˜ê²½?ì„œ ?´ë?ì§€ ?…ë¡œ???œë„...');
      }

      final id = const Uuid().v4();
      final ref = _st.ref().child('heritages/$heritageId/$folder/$id.jpg');

      // ???˜ê²½?ì„œ??ë©”í??°ì´???¤ì • ê°œì„ 
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        cacheControl: 'max-age=31536000', // 1??ìºì‹œ
        customMetadata: {
          'heritageId': heritageId,
          'folder': folder,
          'uploadedAt': DateTime.now().toIso8601String(),
          'size': bytes.length.toString(),
        },
      );

      final uploadTask = await ref.putData(bytes, metadata).timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          throw TimeoutException('?´ë?ì§€ ?…ë¡œ???œê°„??ì´ˆê³¼?˜ì—ˆ?µë‹ˆ??');
        },
      );

      if (uploadTask.state == TaskState.success) {
        final downloadUrl = await ref.getDownloadURL();
        debugPrint('???´ë?ì§€ ?…ë¡œ???±ê³µ: $downloadUrl');
        return downloadUrl;
      } else {
        throw Exception('Upload failed with state: ${uploadTask.state}');
      }
    } on TimeoutException {
      debugPrint('Image upload timed out.');
      rethrow;
    } catch (e, stackTrace) {
      // ErrorHandlerë¥??¬ìš©???ëŸ¬ ë¡œê¹…
      ErrorHandler.logFirebaseError(e, 'uploadImage', stackTrace: stackTrace);

      // HTTP ?˜ê²½?ì„œ??Service Worker ?¤ë¥˜??ê²½ìš° ?¹ë³„ ì²˜ë¦¬
      if (kIsWeb &&
          (e.toString().contains('Service Worker') ||
              e.toString().contains('Secure Context') ||
              e.toString().contains('not secure'))) {
        throw SecureContextException(
            '?´ë?ì§€ ?…ë¡œ???¤íŒ¨: HTTPS ?˜ê²½?ì„œë§??¬ìš© ê°€?¥í•©?ˆë‹¤.\n'
            'Firebase Hosting??ë°°í¬?˜ê±°??HTTPS ?˜ê²½?ì„œ ?¤í–‰?´ì£¼?¸ìš”.');
      }

      // ?¬ìš©??ì¹œí™”???ëŸ¬ ë©”ì‹œì§€
      final userMessage = ErrorHandler.getUserFriendlyMessage(e);
      throw Exception(userMessage);
    }
  }

  /// ?„í™© ?¬ì§„ ë¬¸ì„œ ?ì„±
  Future<void> addPhoto({
    required String heritageId,
    required String heritageName,
    required String title,
    required Uint8List imageBytes,
    required Future<ui.Size> Function() sizeGetter,
    String folder = 'photos',
  }) async {
    final url = await uploadImage(
      heritageId: heritageId,
      folder: folder,
      bytes: imageBytes,
    );
    final size = await sizeGetter();

    final col = _fs.collection('heritages').doc(heritageId).collection(folder);
    final id = const Uuid().v4();
    await col.doc(id).set({
      'url': url,
      'title': title,
      'heritageName': heritageName,
      'width': size.width,
      'height': size.height,
      'bytes': imageBytes.length,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// ?ìƒë¶€ ì¡°ì‚¬ ë¬¸ì„œ ?ì„± (AI ê²°ê³¼ ?¬í•¨)
  /// ?ìƒë¶€ ì¡°ì‚¬ ë¬¸ì„œ ?ì„± (AI ê²°ê³¼ ?¬í•¨)
  Future<void> addDamageSurvey({
    required String heritageId,
    required String heritageName,
    required Uint8List imageBytes,   // ??bytes ì§ì ‘ ë°›ë„ë¡??˜ì •
    required List<Map<String, dynamic>> detections,
    String? desc,
    String? location,         // ?ìƒ ?„ì¹˜
    String? phenomenon,       // ?ìƒ ?„ìƒ
    String? inspectorOpinion, // ì¡°ì‚¬???˜ê²¬
    String? severityGrade,    // A~F
    Map<String, dynamic>? detailInputs, // ?¬í™”ì¡°ì‚¬ ?…ë ¥ê°?
  }) async {
    // ??Firebase Storage ?…ë¡œ??+ ?¤ìš´ë¡œë“œ URL ?•ë³´
    final imageUrl = await uploadImage(
      heritageId: heritageId,
      folder: 'damage_surveys',
      bytes: imageBytes,
    );

    final col = _fs
        .collection('heritages')
        .doc(heritageId)
        .collection('damage_surveys');
    final id = const Uuid().v4();

    await col.doc(id).set({
      'imageUrl': imageUrl,    // ??getDownloadURL() ë°˜í™˜ê°??€??
      'detections': detections,
      'heritageName': heritageName,
      'desc': desc ?? '?ìƒë¶€ ì¡°ì‚¬',
      if (location != null) 'location': location,
      if (phenomenon != null) 'phenomenon': phenomenon,
      if (inspectorOpinion != null) 'inspectorOpinion': inspectorOpinion,
      if (severityGrade != null) 'severityGrade': severityGrade,
      if (detailInputs != null) 'detailInputs': detailInputs,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// ?„í™© ?¬ì§„ ?¤íŠ¸ë¦?(ìµœì ??
  Stream<QuerySnapshot<Map<String, dynamic>>> photosStream(String heritageId, {String folder = 'photos'}) {
    return _fs
        .collection('heritages')
        .doc(heritageId)
        .collection(folder)
        .orderBy('timestamp', descending: true)
        .limit(20) // ìµœë? 20ê°œë¡œ ?œí•œ?˜ì—¬ ?±ëŠ¥ ?¥ìƒ
        .snapshots();
  }

  /// ?ìƒë¶€ ì¡°ì‚¬ ?¤íŠ¸ë¦?(ìµœì‹  ë¨¼ì?) - ìµœì ??
  Stream<QuerySnapshot<Map<String, dynamic>>> damageStream(String heritageId) {
    return _fs
        .collection('heritages')
        .doc(heritageId)
        .collection('damage_surveys')
        .orderBy('timestamp', descending: true)
        .limit(10) // ìµœë? 10ê°œë¡œ ?œí•œ?˜ì—¬ ?±ëŠ¥ ?¥ìƒ
        .snapshots();
  }

  /// ?„í™© ?¬ì§„ ?? œ (ë¬¸ì„œ + ?¤í† ë¦¬ì?)
  Future<void> deletePhoto({
    required String heritageId,
    required String docId,
    required String url,
    String folder = 'photos',
  }) async {
    try {
      await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection(folder)
          .doc(docId)
          .delete();
    } finally {
      try {
        await _st.refFromURL(url).delete();
      } catch (_) {}
    }
  }

  /// ?ìƒë¶€ ì¡°ì‚¬ ?? œ (ë¬¸ì„œ + ?¤í† ë¦¬ì? ?´ë?ì§€)
  Future<void> deleteDamageSurvey({
    required String heritageId,
    required String docId,
    required String imageUrl,
  }) async {
    try {
      await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('damage_surveys')
          .doc(docId)
          .delete();
    } finally {
      try {
        await _st.refFromURL(imageUrl).delete();
      } catch (_) {}
    }
  }

  /// ?ì„¸ ì¡°ì‚¬ ?°ì´???€??(ë¬¸í™”? ì‚°ë³?êµ¬ì¡°)
  Future<void> addDetailSurvey({
    required String heritageId,
    required String heritageName,
    required Map<String, dynamic> surveyData,
  }) async {
    print('?š¨ FirebaseService.addDetailSurvey ?¸ì¶œ??');
    debugPrint('?š¨ FirebaseService.addDetailSurvey ?¸ì¶œ??');
    
    try {
      // Firebase ?°ê²° ?íƒœ ?•ì¸
      await _fs.enableNetwork();
      print('Firestore network connection verified.');
      
      print('?”¥ Firebase ?€???œì‘...');
      debugPrint('?”¥ Firebase ?€???œì‘...');
      print('  - HeritageId: $heritageId');
      print('  - HeritageName: $heritageName');
      debugPrint('  - HeritageId: $heritageId');
      debugPrint('  - HeritageName: $heritageName');
      debugPrint('  - Firestore ?? ${_fs.app.name}');
      debugPrint('  - ?„ë¡œ?íŠ¸ ID: ${_fs.app.options.projectId}');
      
      // ë¬¸í™”? ì‚°ë³?ì»¬ë ‰??êµ¬ì¡° ?¬ìš© (?¬ì§„ê³??™ì¼??ë°©ì‹)
      final col = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('detail_surveys');
      final id = const Uuid().v4();
      
      debugPrint('  - ì»¬ë ‰??ê²½ë¡œ: heritages/$heritageId/detail_surveys');
      debugPrint('  - ë¬¸ì„œ ID: $id');
      
      // ?€?¥í•  ?°ì´??ì¤€ë¹?(?¬ì§„ê³??™ì¼??êµ¬ì¡°)
      final dataToSave = {
        'heritageId': heritageId,
        'heritageName': heritageName,
        ...surveyData,
        'timestamp': DateTime.now().toIso8601String(),
        'version': 1, // ë²„ì „ ì¶”ê?
      };

      debugPrint('  - ?€?¥í•  ?°ì´???¤ë“¤: ${dataToSave.keys.toList()}');
      debugPrint('  - ?°ì´???¬ê¸°: ${dataToSave.toString().length} ë¬¸ì');
      
      // 1?¨ê³„: set() ë©”ì„œ?œë¡œ ?€??(?¬ì§„ê³??™ì¼??ë°©ì‹)
      debugPrint('  - 1?¨ê³„: set() ë©”ì„œ?œë¡œ ?€???œë„...');
      await col.doc(id).set(dataToSave);
      final docId = id;
      
      debugPrint('??Firebase ?€???„ë£Œ!');
      debugPrint('  - ?€?¥ëœ ë¬¸ì„œ ID: $docId');
      debugPrint('  - ?€?¥ëœ ?œê°„: ${DateTime.now().toIso8601String()}');
      debugPrint('  - ì»¬ë ‰??ê²½ë¡œ: heritages/$heritageId/detail_surveys/$docId');
      
      // 2?¨ê³„: ?€????ì¦‰ì‹œ ?•ì¸
      debugPrint('  - 2?¨ê³„: ?€???•ì¸ ì¤?..');
      final savedDoc = await col.doc(docId).get();
      if (savedDoc.exists) {
        debugPrint('???€???•ì¸ ?±ê³µ - ë¬¸ì„œê°€ ?¤ì œë¡?ì¡´ì¬?©ë‹ˆ??');
        debugPrint('  - ë¬¸ì„œ ?°ì´???¤ë“¤: ${savedDoc.data()?.keys.toList()}');
        
        // 3?¨ê³„: ì¿¼ë¦¬ë¡??¬í™•??(?¬ì§„ê³??™ì¼??ë°©ì‹)
        debugPrint('  - 3?¨ê³„: ì¿¼ë¦¬ë¡??¬í™•??ì¤?..');
        final querySnapshot = await col
            .orderBy('timestamp', descending: true)
            .limit(1)
            .get();
            
        if (querySnapshot.docs.isNotEmpty) {
          debugPrint('??ì¿¼ë¦¬ ?•ì¸ ?±ê³µ - ì¿¼ë¦¬ë¡œë„ ë¬¸ì„œë¥?ì°¾ì„ ???ˆìŠµ?ˆë‹¤!');
          debugPrint('  - ì¿¼ë¦¬ ê²°ê³¼ ë¬¸ì„œ ?? ${querySnapshot.docs.length}');
        } else {
          debugPrint('? ï¸ ì¿¼ë¦¬ ?•ì¸ ?¤íŒ¨ - ì¿¼ë¦¬ë¡?ë¬¸ì„œë¥?ì°¾ì„ ???†ìŠµ?ˆë‹¤.');
        }
        
      } else {
        debugPrint('???€???•ì¸ ?¤íŒ¨ - ë¬¸ì„œê°€ ì¡´ì¬?˜ì? ?ŠìŠµ?ˆë‹¤!');
        throw Exception('ë¬¸ì„œ ?€?????•ì¸ ?¤íŒ¨');
      }
      
    } catch (e) {
      debugPrint('??Firebase ?€???¤íŒ¨: $e');
      debugPrint('  - ?¤ë¥˜ ?€?? ${e.runtimeType}');
      debugPrint('  - ?¤ë¥˜ ë©”ì‹œì§€: ${e.toString()}');
      
      // êµ¬ì²´?ì¸ ?¤ë¥˜ ë¶„ì„
      if (e.toString().contains('permission-denied')) {
        debugPrint('?š¨ ê¶Œí•œ ?¤ë¥˜: Firestore ë³´ì•ˆ ê·œì¹™???•ì¸?˜ì„¸??');
        debugPrint('   Firebase Console ??Firestore Database ??ê·œì¹™');
        debugPrint('   ?„ì¬ ê·œì¹™: allow read, write: if true;');
      } else if (e.toString().contains('network') || e.toString().contains('transport')) {
        debugPrint('?Œ ?¤íŠ¸?Œí¬ ?¤ë¥˜: ?¸í„°???°ê²°???•ì¸?˜ì„¸??');
        debugPrint('   WebChannelConnection ?¤ë¥˜ - ?¤íŠ¸?Œí¬ ?°ê²° ë¬¸ì œ');
        // ?¤íŠ¸?Œí¬ ?¬ì—°ê²??œë„
        try {
          await _fs.enableNetwork();
          debugPrint('?”„ ?¤íŠ¸?Œí¬ ?¬ì—°ê²??œë„ ì¤?..');
        } catch (retryError) {
          debugPrint('???¤íŠ¸?Œí¬ ?¬ì—°ê²??¤íŒ¨: $retryError');
        }
      } else if (e.toString().contains('quota')) {
        debugPrint('?“Š ? ë‹¹??ì´ˆê³¼: Firebase ? ë‹¹?‰ì„ ?•ì¸?˜ì„¸??');
      } else if (e.toString().contains('unavailable')) {
        debugPrint('?”§ ?œë¹„??ë¶ˆê?: Firebase ?œë¹„???íƒœë¥??•ì¸?˜ì„¸??');
      } else if (e.toString().contains('timeout')) {
        debugPrint('???€?„ì•„?? ?”ì²­ ?œê°„??ì´ˆê³¼?˜ì—ˆ?µë‹ˆ??');
      }
      
      rethrow;
    }
  }

  /// ?ì„¸ ì¡°ì‚¬ ?°ì´??ì¡°íšŒ (ë¬¸í™”? ì‚°ë³?êµ¬ì¡°) - ìµœì ??
  Future<QuerySnapshot<Map<String, dynamic>>> getDetailSurveys(String heritageId) async {
    try {
      // ìºì‹œ ?°ì„  ì¡°íšŒë¡??±ëŠ¥ ?¥ìƒ
      return await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('detail_surveys')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get(const GetOptions(source: Source.cache));
    } catch (e) {
      // ìºì‹œ ?¤íŒ¨???œë²„?ì„œ ì¡°íšŒ
      return await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('detail_surveys')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
    }
  }

  /// ?¹ì…˜ ???°ì´???€??
  Future<void> saveSectionForm({
    required String heritageId,
    required String sectionType,
    required dynamic formData,
  }) async {
    try {
      print('?š¨ ?¹ì…˜ ???€???œì‘!');
      debugPrint('?š¨ ?¹ì…˜ ???€???œì‘!');
      
      // Firebase ?°ê²° ?íƒœ ?•ì¸
      await _fs.enableNetwork();
      print('Firestore network connection verified.');
      
      final col = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('section_forms')
          .doc(sectionType);
      
      debugPrint('  - ì»¬ë ‰??ê²½ë¡œ: heritages/$heritageId/section_forms/$sectionType');
      debugPrint('  - HeritageId: $heritageId');
      debugPrint('  - SectionType: $sectionType');
      
      // formDataë¥?Map?¼ë¡œ ë³€??
      Map<String, dynamic> formDataMap;
      if (formData is SectionFormData) {
        formDataMap = formData.toMap();
        debugPrint('  - SectionFormData ë³€???„ë£Œ');
      } else {
        debugPrint('  - formData ?€?? ${formData.runtimeType}');
        formDataMap = formData.toMap();
      }
      
      final dataToSave = <String, dynamic>{
        'heritageId': heritageId,
        'sectionType': sectionType,
        ...formDataMap,
        'timestamp': DateTime.now().toIso8601String(),
        'version': 1,
      };
      
      debugPrint('  - ?€?¥í•  ?°ì´???¤ë“¤: ${dataToSave.keys.toList()}');
      debugPrint('  - ?œëª©: ${dataToSave['title']}');
      debugPrint('  - ?´ìš© ê¸¸ì´: ${dataToSave['content']?.toString().length ?? 0}');
      
      // ?°ì´???€??
      final docRef = await col.collection('items').add(dataToSave);
      final docId = docRef.id;
      
      debugPrint('???¹ì…˜ ???€???„ë£Œ!');
      debugPrint('  - ?€?¥ëœ ë¬¸ì„œ ID: $docId');
      
      // ?€???•ì¸
      final savedDoc = await col.collection('items').doc(docId).get();
      if (savedDoc.exists) {
        debugPrint('???€???•ì¸ ?±ê³µ - ë¬¸ì„œê°€ ?¤ì œë¡?ì¡´ì¬?©ë‹ˆ??');
        debugPrint('  - ë¬¸ì„œ ?°ì´???¤ë“¤: ${savedDoc.data()?.keys.toList()}');
      } else {
        debugPrint('???€???•ì¸ ?¤íŒ¨ - ë¬¸ì„œê°€ ì¡´ì¬?˜ì? ?ŠìŠµ?ˆë‹¤!');
        throw Exception('ë¬¸ì„œ ?€?????•ì¸ ?¤íŒ¨');
      }
      
    } catch (e) {
      debugPrint('???¹ì…˜ ???€???¤íŒ¨: $e');
      debugPrint('  - ?¤ë¥˜ ?€?? ${e.runtimeType}');
      debugPrint('  - ?¤ë¥˜ ë©”ì‹œì§€: ${e.toString()}');
      
      // êµ¬ì²´?ì¸ ?¤ë¥˜ ë¶„ì„
      if (e.toString().contains('permission-denied')) {
        debugPrint('?š¨ ê¶Œí•œ ?¤ë¥˜: Firestore ë³´ì•ˆ ê·œì¹™???•ì¸?˜ì„¸??');
      } else if (e.toString().contains('network') || e.toString().contains('transport')) {
        debugPrint('?Œ ?¤íŠ¸?Œí¬ ?¤ë¥˜: ?¸í„°???°ê²°???•ì¸?˜ì„¸??');
      } else if (e.toString().contains('quota')) {
        debugPrint('?“Š ? ë‹¹??ì´ˆê³¼: Firebase ? ë‹¹?‰ì„ ?•ì¸?˜ì„¸??');
      } else if (e.toString().contains('unavailable')) {
        debugPrint('?”§ ?œë¹„??ë¶ˆê?: Firebase ?œë¹„???íƒœë¥??•ì¸?˜ì„¸??');
      }
      
      rethrow;
    }
  }

  /// ?¹ì…˜ ???°ì´???¤íŠ¸ë¦?ì¡°íšŒ
  Stream<QuerySnapshot<Map<String, dynamic>>> getSectionFormsStream(
    String heritageId,
    String sectionType,
  ) {
    return _fs
        .collection('heritages')
        .doc(heritageId)
        .collection('section_forms')
        .doc(sectionType)
        .collection('items')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// ?¹ì…˜ ???°ì´???? œ
  Future<void> deleteSectionForm(
    String heritageId,
    String sectionType,
    String docId,
  ) async {
    try {
      await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('section_forms')
          .doc(sectionType)
          .collection('items')
          .doc(docId)
          .delete();
      
      debugPrint('???¹ì…˜ ???? œ ?„ë£Œ!');
    } catch (e) {
      debugPrint('???¹ì…˜ ???? œ ?¤íŒ¨: $e');
      rethrow;
    }
  }

  /// Firebase ?°ê²° ?ŒìŠ¤??
  Future<bool> testFirebaseConnection() async {
    try {
      debugPrint('?§ª Firebase ?°ê²° ?ŒìŠ¤???œì‘...');
      debugPrint('  - Firestore ?¸ìŠ¤?´ìŠ¤: ${_fs.app.name}');
      debugPrint('  - ?„ë¡œ?íŠ¸ ID: ${_fs.app.options.projectId}');
      
      // 1. Firestore ?°ê²° ?ŒìŠ¤??
      final testCol = _fs.collection('_test_connection');
      final testDoc = testCol.doc('test_${DateTime.now().millisecondsSinceEpoch}');
      
      debugPrint('  - ?ŒìŠ¤??ì»¬ë ‰?? _test_connection');
      debugPrint('  - ?ŒìŠ¤??ë¬¸ì„œ ID: ${testDoc.id}');
      
      final testData = {
        'test': true,
        'timestamp': DateTime.now().toIso8601String(),
        'message': 'Firebase ?°ê²° ?ŒìŠ¤???±ê³µ!',
        'heritageId': 'test_heritage',
        'heritageName': '?ŒìŠ¤??ë¬¸í™”? ì‚°',
      };
      
      debugPrint('  - ?€?¥í•  ?ŒìŠ¤???°ì´?? $testData');
      
      await testDoc.set(testData);
      debugPrint('??Firestore ?°ê¸° ?ŒìŠ¤???±ê³µ');
      
      // 2. ?½ê¸° ?ŒìŠ¤??
      final snapshot = await testDoc.get();
      if (snapshot.exists) {
        debugPrint('??Firestore ?½ê¸° ?ŒìŠ¤???±ê³µ');
        debugPrint('  - ?ŒìŠ¤???°ì´?? ${snapshot.data()}');
        
        // 3. ?¤ì œ detail_surveys ì»¬ë ‰???ŒìŠ¤??(ë¬¸í™”? ì‚°ë³?êµ¬ì¡°)
        debugPrint('  - detail_surveys ì»¬ë ‰???ŒìŠ¤???œì‘...');
        final detailCol = _fs
            .collection('heritages')
            .doc('test_heritage')
            .collection('detail_surveys');
        final detailDoc = detailCol.doc('test_detail_${DateTime.now().millisecondsSinceEpoch}');
        
        final detailData = {
          'heritageId': 'test_heritage',
          'heritageName': '?ŒìŠ¤??ë¬¸í™”? ì‚°',
          'inspectionResult': '?ŒìŠ¤???ê? ê²°ê³¼',
          'section11': {
            'foundation': '?ŒìŠ¤??ê¸°ë‹¨ë¶€',
            'wall': '?ŒìŠ¤??ì¶•ë?',
            'roof': '?ŒìŠ¤??ì§€ë¶•ë?',
          },
          'timestamp': DateTime.now().toIso8601String(),
        };
        
        await detailDoc.set(detailData);
        debugPrint('??detail_surveys ì»¬ë ‰???°ê¸° ?ŒìŠ¤???±ê³µ');
        
        final detailSnapshot = await detailDoc.get();
        if (detailSnapshot.exists) {
          debugPrint('??detail_surveys ì»¬ë ‰???½ê¸° ?ŒìŠ¤???±ê³µ');
          debugPrint('  - ?€?¥ëœ ?°ì´?? ${detailSnapshot.data()}');
        } else {
          debugPrint('??detail_surveys ì»¬ë ‰???½ê¸° ?ŒìŠ¤???¤íŒ¨');
          return false;
        }
        
        // ?ŒìŠ¤???°ì´???•ë¦¬
        await detailDoc.delete();
        debugPrint('??detail_surveys ?ŒìŠ¤???°ì´???•ë¦¬ ?„ë£Œ');
        
      } else {
        debugPrint('??Firestore ?½ê¸° ?ŒìŠ¤???¤íŒ¨ - ë¬¸ì„œê°€ ì¡´ì¬?˜ì? ?ŠìŒ');
        return false;
      }
      
      // 4. ?ŒìŠ¤???°ì´???? œ
      await testDoc.delete();
      debugPrint('???ŒìŠ¤???°ì´???•ë¦¬ ?„ë£Œ');
      
      debugPrint('?‰ Firebase ?°ê²° ?ŒìŠ¤???„ì „ ?±ê³µ!');
      return true;
      
    } catch (e) {
      debugPrint('??Firebase ?°ê²° ?ŒìŠ¤???¤íŒ¨: $e');
      debugPrint('  - ?¤ë¥˜ ?€?? ${e.runtimeType}');
      debugPrint('  - ?¤ë¥˜ ë©”ì‹œì§€: ${e.toString()}');
      
      // êµ¬ì²´?ì¸ ?¤ë¥˜ ë¶„ì„
      if (e.toString().contains('permission-denied')) {
        debugPrint('?š¨ ê¶Œí•œ ?¤ë¥˜: Firestore ë³´ì•ˆ ê·œì¹™???•ì¸?˜ì„¸??');
      } else if (e.toString().contains('network')) {
        debugPrint('?Œ ?¤íŠ¸?Œí¬ ?¤ë¥˜: ?¸í„°???°ê²°???•ì¸?˜ì„¸??');
      } else if (e.toString().contains('quota')) {
        debugPrint('?“Š ? ë‹¹??ì´ˆê³¼: Firebase ? ë‹¹?‰ì„ ?•ì¸?˜ì„¸??');
      }
      
      return false;
    }
  }

  /// ?¬ìš©??ì¶”ê? êµ??? ì‚° ?ì„±
  Future<String> addCustomHeritage({
    required String kindCode,
    required String kindName,
    required String name,
    required String sojaeji,
    required String addr,
    // ê¸°ë³¸ ê°œìš”(? íƒ)
    String? asdt,
    String? owner,
    String? admin,
    String? lcto,
    String? lcad,
    String? sourceRowId,
  }) async {
    final id = const Uuid().v4();
    final doc = _fs.collection('custom_heritages').doc(id);
    await doc.set({
      'id': 'custom_$id',
      'kindCode': kindCode,
      'kindName': kindName,
      'name': name,
      'sojaeji': sojaeji,
      'addr': addr,
      // ê¸°ë³¸ ê°œìš” ?¸í™˜ ??
      'ccmaName': kindName,
      'ccbaAsdt': asdt,
      'ccbaPoss': owner,
      'ccbaAdmin': admin,
      'ccbaLcto': lcto,
      'ccbaLcad': lcad,
      if (sourceRowId != null) 'sourceRowId': sourceRowId,
      'timestamp': DateTime.now().toIso8601String(),
    });
    return id;
  }

  /// ?¬ìš©??ì¶”ê? êµ??? ì‚° ?˜ì •
  Future<void> updateCustomHeritage({
    required String docId,
    required String kindCode,
    required String kindName,
    required String name,
    required String sojaeji,
    required String addr,
    String? asdt,
    String? owner,
    String? admin,
    String? lcto,
    String? lcad,
    String? sourceRowId,
  }) async {
    String? normalize(String? v) {
      if (v == null) return null;
      final trimmed = v.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final payload = {
      'kindCode': kindCode,
      'kindName': kindName,
      'name': name,
      'sojaeji': sojaeji,
      'addr': addr,
      'ccmaName': kindName,
      'ccbaAsdt': normalize(asdt),
      'ccbaPoss': normalize(owner),
      'ccbaAdmin': normalize(admin),
      'ccbaLcto': normalize(lcto),
      'ccbaLcad': normalize(lcad),
      if (sourceRowId != null) 'sourceRowId': sourceRowId,
      'timestamp': DateTime.now().toIso8601String(),
    };

    await _fs.collection('custom_heritages').doc(docId).update(payload);
  }

  /// ?¬ìš©??ì¶”ê? êµ??? ì‚° ?¤íŠ¸ë¦?
  Stream<QuerySnapshot<Map<String, dynamic>>> customHeritagesStream() {
    return _fs
        .collection('custom_heritages')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// ?¬ìš©??ì¶”ê? êµ??? ì‚° ?? œ
  Future<void> deleteCustomHeritage(String id) async {
    await _fs.collection('custom_heritages').doc(id).delete();
  }


  /// ?„ë…„???ìƒë¶€ ì¡°ì‚¬ ?¬ì§„ ë¡œë“œ
  /// ë¶€?¬ëª…, ë°©í–¥, ë²ˆí˜¸, ?„ì¹˜ë¡?ê²€?‰í•˜??ê°€??ìµœê·¼ ?„ë…„???°ì´??ë°˜í™˜
  Future<String?> fetchPreviousYearPhoto({
    required String heritageId,
    String? location,
    String? partName,
    String? direction,
    String? number,
    String? position,
  }) async {
    try {
      // ?„ì¬ ?„ë„?€ ?„ë…„??ê³„ì‚°
      final now = DateTime.now();
      final currentYear = now.year;
      final lastYear = currentYear - 1;

      // ?„ë…„???œì‘/ì¢…ë£Œ ?œê°„
      final lastYearStart = DateTime(lastYear, 1, 1);
      final lastYearEnd = DateTime(lastYear, 12, 31, 23, 59, 59);

      // ?ìƒë¶€ ì¡°ì‚¬ ì»¬ë ‰??ì¿¼ë¦¬
      var query = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('damage_surveys')
          .where('timestamp', isGreaterThanOrEqualTo: lastYearStart.toIso8601String())
          .where('timestamp', isLessThanOrEqualTo: lastYearEnd.toIso8601String());

      // location ?„ë“œë¡?ê²€??(?„ì²´ ?„ì¹˜ ?•ë³´ ?¬í•¨)
      if (location != null && location.isNotEmpty) {
        query = query.where('location', isEqualTo: location);
      }

      final snapshot = await query
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('?” ?„ë…„??ì¡°ì‚¬ ?¬ì§„ ?†ìŒ (heritageId: $heritageId, location: $location)');
        return null;
      }

      final doc = snapshot.docs.first;
      final data = doc.data();
      final imageUrl = data['imageUrl'] as String?;

      if (imageUrl != null && imageUrl.isNotEmpty) {
        debugPrint('???„ë…„??ì¡°ì‚¬ ?¬ì§„ ë¡œë“œ ?±ê³µ: $imageUrl');
        return imageUrl;
      }

      return null;
    } catch (e) {
      debugPrint('???„ë…„???¬ì§„ ë¡œë“œ ?¤íŒ¨: $e');
      return null;
    }
  }

  /// ?°ë„ë³??°ì´???€??
  Future<void> saveYearData(String heritageId, String year, Map<String, dynamic> data) async {
    try {
      debugPrint('?“… ?°ë„ë³??°ì´???€???œì‘: $heritageId, $year');
      
      final docRef = _fs.collection('heritages').doc(heritageId).collection('yearly_data').doc(year);
      
      await docRef.set({
        ...data,
        'year': year,
        'heritageId': heritageId,
        'lastUpdated': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      debugPrint('???°ë„ë³??°ì´???€???„ë£Œ: $year');
    } catch (e) {
      debugPrint('???°ë„ë³??°ì´???€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?°ë„ë³??°ì´??ë¶ˆëŸ¬?¤ê¸°
  Future<Map<String, dynamic>?> getYearData(String heritageId, String year) async {
    try {
      debugPrint('?“… ?°ë„ë³??°ì´??ë¶ˆëŸ¬?¤ê¸° ?œì‘: $heritageId, $year');
      
      final docRef = _fs.collection('heritages').doc(heritageId).collection('yearly_data').doc(year);
      final doc = await docRef.get();
      
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        debugPrint('???°ë„ë³??°ì´??ë¶ˆëŸ¬?¤ê¸° ?„ë£Œ: $year');
        return data;
      } else {
        debugPrint('? ï¸ ?°ë„ë³??°ì´???†ìŒ: $year');
        return null;
      }
    } catch (e) {
      debugPrint('???°ë„ë³??°ì´??ë¶ˆëŸ¬?¤ê¸° ?¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?°ë„ë³??°ì´??ëª©ë¡ ì¡°íšŒ
  Future<List<String>> getYearList(String heritageId) async {
    try {
      debugPrint('?“… ?°ë„ë³??°ì´??ëª©ë¡ ì¡°íšŒ ?œì‘: $heritageId');
      
      final querySnapshot = await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('yearly_data')
          .orderBy('year', descending: true)
          .get();
      
      final years = querySnapshot.docs.map((doc) => doc.id).toList();
      debugPrint('???°ë„ë³??°ì´??ëª©ë¡ ì¡°íšŒ ?„ë£Œ: $years');
      return years;
    } catch (e) {
      debugPrint('???°ë„ë³??°ì´??ëª©ë¡ ì¡°íšŒ ?¤íŒ¨: $e');
      return [];
    }
  }

  /// ë©”í? ?•ë³´ ?€??(ì¡°ì‚¬ ?¼ì, ì¡°ì‚¬ ê¸°ê?, ì¡°ì‚¬??
  Future<void> saveMetaInfo({
    required String heritageId,
    required String heritageName,
    required String surveyDate,
    required String organization,
    required String investigator,
  }) async {
    try {
      debugPrint('?“‹ ë©”í? ?•ë³´ ?€???œì‘: $heritageId');
      
      await _fs.collection('heritages').doc(heritageId).set({
        'metaInfo': {
          'surveyDate': surveyDate,
          'organization': organization,
          'investigator': investigator,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        'heritageName': heritageName,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      debugPrint('??ë©”í? ?•ë³´ ?€???„ë£Œ');
    } catch (e) {
      debugPrint('??ë©”í? ?•ë³´ ?€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ë©”í? ?•ë³´ ë¶ˆëŸ¬?¤ê¸°
  Future<Map<String, dynamic>?> getMetaInfo(String heritageId) async {
    try {
      debugPrint('?“‹ ë©”í? ?•ë³´ ë¶ˆëŸ¬?¤ê¸° ?œì‘: $heritageId');
      
      final doc = await _fs.collection('heritages').doc(heritageId).get();
      
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final metaInfo = data['metaInfo'] as Map<String, dynamic>?;
        debugPrint('??ë©”í? ?•ë³´ ë¶ˆëŸ¬?¤ê¸° ?„ë£Œ');
        return metaInfo;
      } else {
        debugPrint('? ï¸ ë©”í? ?•ë³´ ?†ìŒ');
        return null;
      }
    } catch (e) {
      debugPrint('??ë©”í? ?•ë³´ ë¶ˆëŸ¬?¤ê¸° ?¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?ìƒë¶€ ì¡°ì‚¬ ?°ì´???€??
  Future<String> saveDamageSurvey({
    required String heritageId,
    required Map<String, dynamic> data,
  }) async {
    try {
      debugPrint('?” ?ìƒë¶€ ì¡°ì‚¬ ?°ì´???€???œì‘: $heritageId');
      
      final docRef = _fs.collection('heritages').doc(heritageId).collection('damage_surveys').doc();
      
      await docRef.set({
        ...data,
        'heritageId': heritageId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      debugPrint('???ìƒë¶€ ì¡°ì‚¬ ?°ì´???€???„ë£Œ: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      debugPrint('???ìƒë¶€ ì¡°ì‚¬ ?°ì´???€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?ìƒë¶€ ì¡°ì‚¬ ?°ì´???…ë°?´íŠ¸
  Future<void> updateDamageSurvey({
    required String heritageId,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    try {
      debugPrint('?” ?ìƒë¶€ ì¡°ì‚¬ ?°ì´???…ë°?´íŠ¸ ?œì‘: $heritageId/$docId');
      
      final docRef = _fs.collection('heritages').doc(heritageId).collection('damage_surveys').doc(docId);
      
      await docRef.update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      debugPrint('???ìƒë¶€ ì¡°ì‚¬ ?°ì´???…ë°?´íŠ¸ ?„ë£Œ: $docId');
    } catch (e) {
      debugPrint('???ìƒë¶€ ì¡°ì‚¬ ?°ì´???…ë°?´íŠ¸ ?¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?˜ì • ?´ë ¥ ?€??
  Future<void> saveEditHistory({
    required String heritageId,
    required String sectionType, // 'inspectionResult', 'preservationItems', 'management'
    required String editor,
    required List<String> changedFields,
  }) async {
    try {
      debugPrint('?“ ?˜ì • ?´ë ¥ ?€???œì‘: $heritageId/$sectionType');
      
      final col = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('edit_history');
      
      await col.add({
        'sectionType': sectionType,
        'editor': editor,
        'changedFields': changedFields,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': DateTime.now().toIso8601String(),
      });
      
      debugPrint('???˜ì • ?´ë ¥ ?€???„ë£Œ');
    } catch (e) {
      debugPrint('???˜ì • ?´ë ¥ ?€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?˜ì • ?´ë ¥ ì¡°íšŒ
  Stream<QuerySnapshot<Map<String, dynamic>>> editHistoryStream(String heritageId) {
    return _fs
        .collection('heritages')
        .doc(heritageId)
        .collection('edit_history')
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots();
  }

  /// ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?°ì´???€??(?˜ì • ?´ë ¥ ?¬í•¨)
  Future<void> saveInvestigatorOpinionSection({
    required String heritageId,
    required String sectionType,
    required Map<String, dynamic> data,
    String? editor,
    List<String>? changedFields,
  }) async {
    try {
      debugPrint('?’¾ ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?€???œì‘: $heritageId/$sectionType');
      
      final docRef = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('investigator_opinion')
          .doc(sectionType);
      
      await docRef.set({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
        'lastEditor': editor ?? 'current-user',
      }, SetOptions(merge: true));
      
      // ?˜ì • ?´ë ¥ ?€??
      if (editor != null && changedFields != null && changedFields.isNotEmpty) {
        await saveEditHistory(
          heritageId: heritageId,
          sectionType: sectionType,
          editor: editor,
          changedFields: changedFields,
        );
      }
      
      debugPrint('??ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?€???„ë£Œ');
    } catch (e) {
      debugPrint('??ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?ìƒ ?‰ê? ?”ì•½ ?€??
  Future<void> saveDamageAssessmentSummary({
    required String heritageId,
    required Map<String, dynamic> damageSummary,
  }) async {
    try {
      debugPrint('?’¾ ?ìƒ ?‰ê? ?”ì•½ ?€???œì‘: $heritageId');
      
      final docRef = _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('detail_surveys')
          .doc('damage_assessment_summary');
      
      await docRef.set({
        ...damageSummary,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      debugPrint('???ìƒ ?‰ê? ?”ì•½ ?€???„ë£Œ');
    } catch (e) {
      debugPrint('???ìƒ ?‰ê? ?”ì•½ ?€???¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?ìƒ ?‰ê? ?”ì•½ ì¡°íšŒ
  Future<Map<String, dynamic>?> getDamageAssessmentSummary({
    required String heritageId,
  }) async {
    try {
      debugPrint('?“– ?ìƒ ?‰ê? ?”ì•½ ì¡°íšŒ ?œì‘: $heritageId');
      
      final doc = await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('detail_surveys')
          .doc('damage_assessment_summary')
          .get();
      
      if (!doc.exists) {
        debugPrint('? ï¸ ?ìƒ ?‰ê? ?”ì•½ ?°ì´???†ìŒ');
        return null;
      }
      
      final data = doc.data();
      debugPrint('???ìƒ ?‰ê? ?”ì•½ ì¡°íšŒ ?„ë£Œ');
      return data;
    } catch (e) {
      debugPrint('???ìƒ ?‰ê? ?”ì•½ ì¡°íšŒ ?¤íŒ¨: $e');
      rethrow;
    }
  }

  /// ?ìƒ ?‰ê? ?”ì•½ ?¤íŠ¸ë¦?(?¤ì‹œê°??…ë°?´íŠ¸)
  Stream<DocumentSnapshot<Map<String, dynamic>>> damageAssessmentSummaryStream(
    String heritageId,
  ) {
    return _fs
        .collection('heritages')
        .doc(heritageId)
        .collection('detail_surveys')
        .doc('damage_assessment_summary')
        .snapshots();
  }

  /// ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ?°ì´??ì¡°íšŒ
  Future<Map<String, dynamic>?> getInvestigatorOpinionSection({
    required String heritageId,
    required String sectionType,
  }) async {
    try {
      final doc = await _fs
          .collection('heritages')
          .doc(heritageId)
          .collection('investigator_opinion')
          .doc(sectionType)
          .get();
      
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      debugPrint('??ì¡°ì‚¬???˜ê²¬ ?¹ì…˜ ì¡°íšŒ ?¤íŒ¨: $e');
      return null;
    }
  }

}
