import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'models.dart';
import 'profile_repository.dart';

class AdmissionDocumentRecord {
  const AdmissionDocumentRecord({
    required this.documentId,
    required this.userId,
    required this.documentType,
    required this.name,
    required this.category,
    required this.status,
    required this.notes,
    required this.fileName,
    required this.fileUrl,
    required this.storagePath,
    this.createdAt,
    this.updatedAt,
  });

  final String documentId;
  final String userId;
  final String documentType;
  final String name;
  final String category;
  final DocumentStatus status;
  final String notes;
  final String fileName;
  final String fileUrl;
  final String storagePath;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasUploadedFile => fileUrl.isNotEmpty && storagePath.isNotEmpty;

  AdmissionDocumentRecord copyWith({
    String? documentId,
    String? userId,
    String? documentType,
    String? name,
    String? category,
    DocumentStatus? status,
    String? notes,
    String? fileName,
    String? fileUrl,
    String? storagePath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AdmissionDocumentRecord(
      documentId: documentId ?? this.documentId,
      userId: userId ?? this.userId,
      documentType: documentType ?? this.documentType,
      name: name ?? this.name,
      category: category ?? this.category,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      fileName: fileName ?? this.fileName,
      fileUrl: fileUrl ?? this.fileUrl,
      storagePath: storagePath ?? this.storagePath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AdmissionDocumentRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    return AdmissionDocumentRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      documentType:
          (json['documentType'] as String? ?? json['id'] as String? ?? '')
              .trim(),
      name: (json['name'] as String? ?? '').trim(),
      category: (json['category'] as String? ?? '').trim(),
      status: documentStatusFromName(json['status'] as String?),
      notes: (json['notes'] as String? ?? '').trim(),
      fileName: (json['fileName'] as String? ?? '').trim(),
      fileUrl: (json['fileUrl'] as String? ?? '').trim(),
      storagePath: (json['storagePath'] as String? ?? '').trim(),
      createdAt: _documentDate(json['createdAt']),
      updatedAt: _documentDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'documentType': documentType,
      'id': documentType,
      'name': name,
      'category': category,
      'status': status.name,
      'notes': notes,
      'fileName': fileName,
      'fileUrl': fileUrl,
      'storagePath': storagePath,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class DocumentsSnapshot {
  const DocumentsSnapshot({
    required this.documents,
    required this.userId,
    required this.usingFirestoreData,
    required this.uploadEnabled,
  });

  final List<AdmissionDocumentRecord> documents;
  final String? userId;
  final bool usingFirestoreData;
  final bool uploadEnabled;

  factory DocumentsSnapshot.fromLocal(AppState state) {
    final fallbackUserId = state.profile.remoteDocumentId.isNotEmpty
        ? state.profile.remoteDocumentId
        : (state.profile.accountEmail.isNotEmpty
              ? state.profile.accountEmail
              : 'local_user');
    return DocumentsSnapshot(
      documents: buildRequiredDocumentTemplate(
        userId: fallbackUserId,
        localDocuments: state.documents,
      ),
      userId: fallbackUserId,
      usingFirestoreData: false,
      uploadEnabled: false,
    );
  }

  int get completedCount =>
      documents.where((doc) => doc.status == DocumentStatus.approved).length;

  double get progressPercent {
    if (documents.isEmpty) {
      return 0;
    }
    return completedCount / documents.length;
  }
}

class DocumentsRepository {
  const DocumentsRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<DocumentsSnapshot> watchDocuments(AppState state) async* {
    final fallback = DocumentsSnapshot.fromLocal(state);
    final userId = await resolveUserId(state);
    if (userId == null || userId.isEmpty) {
      yield fallback;
      return;
    }

    final firestore = await _firestore();
    final storage = await _storage();
    if (firestore == null) {
      yield fallback;
      return;
    }

    yield* firestore
        .collection('documents')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final remoteDocuments = snapshot.docs
              .map(
                (doc) =>
                    AdmissionDocumentRecord.fromFirestore(doc.id, doc.data()),
              )
              .toList();
          final mergedDocuments = _mergeDocuments(
            template: buildRequiredDocumentTemplate(
              userId: userId,
              localDocuments: state.documents,
            ),
            remoteDocuments: remoteDocuments,
          );
          return DocumentsSnapshot(
            documents: mergedDocuments,
            userId: userId,
            usingFirestoreData: true,
            uploadEnabled: storage != null,
          );
        });
  }

  Future<bool> updateDocumentStatus({
    required String userId,
    required AdmissionDocumentRecord document,
    required DocumentStatus status,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    await firestore
        .collection('documents')
        .doc(_documentIdFor(userId, document.documentType))
        .set(
          document
              .copyWith(
                userId: userId,
                status: status,
                createdAt: document.createdAt ?? DateTime.now(),
                updatedAt: DateTime.now(),
              )
              .toFirestore(),
          SetOptions(merge: true),
        );
    return true;
  }

  Future<bool> saveDocumentNotes({
    required String userId,
    required AdmissionDocumentRecord document,
    required String notes,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    await firestore
        .collection('documents')
        .doc(_documentIdFor(userId, document.documentType))
        .set(
          document
              .copyWith(
                userId: userId,
                notes: notes.trim(),
                createdAt: document.createdAt ?? DateTime.now(),
                updatedAt: DateTime.now(),
              )
              .toFirestore(),
          SetOptions(merge: true),
        );
    return true;
  }

  Future<PlatformFile?> pickSupportedFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      withData: true,
      allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
    );
    if (result == null || result.files.isEmpty) {
      return null;
    }
    return result.files.first;
  }

  Future<AdmissionDocumentRecord> uploadDocument({
    required String userId,
    required AdmissionDocumentRecord document,
    required PlatformFile file,
    required void Function(double progress) onProgress,
  }) async {
    final firestore = await _firestore();
    final storage = await _storage();
    if (firestore == null || storage == null) {
      throw StateError('Firebase Storage is not configured yet.');
    }

    final Uint8List? bytes = file.bytes;
    if (bytes == null) {
      throw StateError('The selected file could not be read.');
    }

    final safeName = _safeFileName(file.name);
    final storagePath =
        'users/$userId/documents/${document.documentType}/${DateTime.now().millisecondsSinceEpoch}_$safeName';
    final metadata = SettableMetadata(
      contentType: _contentTypeForFile(file.name),
    );
    final uploadTask = storage.ref(storagePath).putData(bytes, metadata);

    final subscription = uploadTask.snapshotEvents.listen((snapshot) {
      final totalBytes = snapshot.totalBytes;
      if (totalBytes <= 0) {
        return;
      }
      onProgress(snapshot.bytesTransferred / totalBytes);
    });

    try {
      final taskSnapshot = await uploadTask;
      final fileUrl = await taskSnapshot.ref.getDownloadURL();
      final uploadedDocument = document.copyWith(
        userId: userId,
        status: document.status == DocumentStatus.approved
            ? DocumentStatus.approved
            : DocumentStatus.uploaded,
        fileName: file.name,
        fileUrl: fileUrl,
        storagePath: storagePath,
        createdAt: document.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await firestore
          .collection('documents')
          .doc(_documentIdFor(userId, document.documentType))
          .set(uploadedDocument.toFirestore(), SetOptions(merge: true));

      await firestore.collection('uploads').add({
        'userId': userId,
        'documentType': document.documentType,
        'fileName': file.name,
        'fileUrl': fileUrl,
        'storagePath': storagePath,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return uploadedDocument;
    } finally {
      await subscription.cancel();
    }
  }

  Future<bool> deleteUploadedFile({
    required String userId,
    required AdmissionDocumentRecord document,
  }) async {
    final firestore = await _firestore();
    final storage = await _storage();
    if (firestore == null || storage == null) {
      return false;
    }

    if (document.storagePath.isNotEmpty) {
      try {
        await storage.ref(document.storagePath).delete();
      } catch (_) {}
    }

    final resetStatus = document.notes.trim().isEmpty
        ? DocumentStatus.notStarted
        : DocumentStatus.inProgress;
    await firestore
        .collection('documents')
        .doc(_documentIdFor(userId, document.documentType))
        .set({
          'userId': userId,
          'documentType': document.documentType,
          'id': document.documentType,
          'name': document.name,
          'category': document.category,
          'status': resetStatus.name,
          'notes': document.notes,
          'fileName': '',
          'fileUrl': '',
          'storagePath': '',
          'updatedAt': FieldValue.serverTimestamp(),
          'createdAt': document.createdAt == null
              ? FieldValue.serverTimestamp()
              : Timestamp.fromDate(document.createdAt!),
        }, SetOptions(merge: true));

    final uploadMatches = await firestore
        .collection('uploads')
        .where('userId', isEqualTo: userId)
        .where('documentType', isEqualTo: document.documentType)
        .where('storagePath', isEqualTo: document.storagePath)
        .get();
    for (final uploadDoc in uploadMatches.docs) {
      await uploadDoc.reference.delete();
    }

    return true;
  }

  Future<FirebaseFirestore?> _firestore() async {
    try {
      final app = await ensureFirebaseApp();
      if (app == null) {
        return null;
      }
      return FirebaseFirestore.instanceFor(app: app);
    } catch (_) {
      return null;
    }
  }

  Future<FirebaseStorage?> _storage() async {
    try {
      final app = await ensureFirebaseApp();
      if (app == null) {
        return null;
      }
      return FirebaseStorage.instanceFor(app: app);
    } catch (_) {
      return null;
    }
  }

  String _documentIdFor(String userId, String documentType) {
    final safeUserId = userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${safeUserId}_$documentType';
  }
}

List<AdmissionDocumentRecord> buildRequiredDocumentTemplate({
  required String userId,
  required List<TrackerDocument> localDocuments,
}) {
  final localById = {
    for (final document in localDocuments) document.id: document,
  };

  final templates = <AdmissionDocumentRecord>[
    _requiredDocument(
      userId: userId,
      documentType: 'passport',
      name: 'Passport',
      category: 'Identity',
      localById: localById,
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'transcript',
      name: 'Transcript',
      category: 'Academic',
      localById: localById,
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'diploma_certificate',
      name: 'Diploma / Certificate',
      category: 'Academic',
      localById: localById,
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'english_test_result',
      name: 'English Test Result',
      category: 'Tests',
      localById: localById,
      fallbackLocalId: 'ielts',
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'motivation_letter',
      name: 'Motivation Letter',
      category: 'Essays',
      localById: localById,
      fallbackLocalId: 'motivation',
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'recommendation_letter',
      name: 'Recommendation Letter',
      category: 'References',
      localById: localById,
      fallbackLocalId: 'recommendation',
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'cv',
      name: 'CV',
      category: 'Profile',
      localById: localById,
    ),
    _requiredDocument(
      userId: userId,
      documentType: 'portfolio',
      name: 'Portfolio',
      category: 'Creative',
      localById: localById,
    ),
  ];

  return templates;
}

List<AdmissionDocumentRecord> _mergeDocuments({
  required List<AdmissionDocumentRecord> template,
  required List<AdmissionDocumentRecord> remoteDocuments,
}) {
  final remoteByType = {
    for (final document in remoteDocuments) document.documentType: document,
  };

  return template.map((document) {
    final remote = remoteByType[document.documentType];
    if (remote == null) {
      return document;
    }
    return document.copyWith(
      documentId: remote.documentId,
      userId: remote.userId,
      status: remote.status,
      notes: remote.notes,
      fileName: remote.fileName,
      fileUrl: remote.fileUrl,
      storagePath: remote.storagePath,
      createdAt: remote.createdAt,
      updatedAt: remote.updatedAt,
    );
  }).toList();
}

AdmissionDocumentRecord _requiredDocument({
  required String userId,
  required String documentType,
  required String name,
  required String category,
  required Map<String, TrackerDocument> localById,
  String? fallbackLocalId,
}) {
  final localDocument =
      localById[documentType] ??
      (fallbackLocalId == null ? null : localById[fallbackLocalId]);
  return AdmissionDocumentRecord(
    documentId: '',
    userId: userId,
    documentType: documentType,
    name: name,
    category: category,
    status: localDocument?.status ?? DocumentStatus.notStarted,
    notes: '',
    fileName: '',
    fileUrl: '',
    storagePath: '',
  );
}

DateTime? _documentDate(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

String _safeFileName(String value) {
  return value.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
}

String _contentTypeForFile(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) {
    return 'application/pdf';
  }
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  return 'application/octet-stream';
}
