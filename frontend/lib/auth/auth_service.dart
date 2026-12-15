import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api',
);

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    required this.readAt,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final DateTime? readAt;
  final DateTime createdAt;

  factory ConversationMessage.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final conversationId = json['conversation_id'];
    final senderId = json['sender_id'];
    final readAt = json['read_at'];
    final createdAt = json['created_at'];
    if ((id is! int && id is! String) ||
        (conversationId is! int && conversationId is! String) ||
        (senderId is! int && senderId is! String) ||
        json['content'] is! String ||
        (readAt != null && readAt is! String) ||
        createdAt is! String) {
      throw const AuthFailure('Data pesan dari server tidak valid.');
    }

    return ConversationMessage(
      id: id.toString(),
      conversationId: conversationId.toString(),
      senderId: senderId.toString(),
      content: json['content'] as String,
      readAt: readAt == null ? null : _parseApiDateTime(readAt),
      createdAt: _parseApiDateTime(createdAt),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.data,
    required this.readAt,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic>? data;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  factory AppNotification.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final data = json['data'];
    final readAt = json['read_at'];
    final createdAt = json['created_at'];
    if ((id is! int && id is! String) ||
        json['type'] is! String ||
        json['title'] is! String ||
        json['body'] is! String ||
        (data != null && data is! Map<String, dynamic>) ||
        (readAt != null && readAt is! String) ||
        createdAt is! String) {
      throw const AuthFailure('Data notifikasi dari server tidak valid.');
    }

    return AppNotification(
      id: id.toString(),
      type: json['type'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      data: data == null ? null : Map<String, dynamic>.from(data),
      readAt: readAt == null ? null : _parseApiDateTime(readAt),
      createdAt: _parseApiDateTime(createdAt),
    );
  }
}

abstract interface class SessionTokenStore {
  Future<String?> read();

  Future<void> write(String token);

  Future<void> delete();
}

class SecureSessionTokenStore implements SessionTokenStore {
  SecureSessionTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'sanctum_bearer_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

class StudentRegistration {
  const StudentRegistration({
    required this.name,
    required this.email,
    required this.password,
    required this.passwordConfirmation,
    required this.nim,
    required this.universityName,
    required this.studyProgram,
    required this.whatsappNumber,
  });

  final String name;
  final String email;
  final String password;
  final String passwordConfirmation;
  final String nim;
  final String universityName;
  final String studyProgram;
  final String whatsappNumber;

  Map<String, String> toRequestBody() => {
    'name': name,
    'email': email,
    'password': password,
    'password_confirmation': passwordConfirmation,
    'nim': nim,
    'university_name': universityName,
    'study_program': studyProgram,
    'whatsapp_number': whatsappNumber,
  };
}

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    required this.studentProfile,
  });

  final String id;
  final String name;
  final String email;
  final String? role;
  final Map<String, dynamic>? studentProfile;

  factory AuthenticatedUser.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final role = json['role'];
    final profile = json['student_profile'];

    if ((id is! int && id is! String) ||
        name is! String ||
        email is! String ||
        (role != null && role is! String) ||
        !json.containsKey('student_profile') ||
        (profile != null && profile is! Map<String, dynamic>) ||
        (profile is Map<String, dynamic> &&
            (!profile.containsKey('profile_photo_url') ||
                (profile['profile_photo_url'] != null &&
                    profile['profile_photo_url'] is! String)))) {
      throw const AuthFailure('Respons profil dari server tidak valid.');
    }

    return AuthenticatedUser(
      id: id.toString(),
      name: name,
      email: email,
      role: role as String?,
      studentProfile: profile == null
          ? null
          : Map<String, dynamic>.from(profile),
    );
  }

  factory AuthenticatedUser.fromRegistrationResponse(
    Map<String, dynamic> json,
  ) {
    final user = json['user'];
    final profile = json['student_profile'];

    if (user is! Map<String, dynamic> || profile is! Map<String, dynamic>) {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    final userId = profile['user_id'];
    final photoUrl = profile['profile_photo_url'];
    if (!profile.containsKey('nim') ||
        !profile.containsKey('university_name') ||
        !profile.containsKey('study_program') ||
        !profile.containsKey('whatsapp_number') ||
        !profile.containsKey('profile_photo_url') ||
        (userId is! int && userId is! String) ||
        profile['nim'] is! String ||
        profile['university_name'] is! String ||
        profile['study_program'] is! String ||
        profile['whatsapp_number'] is! String ||
        (photoUrl != null && photoUrl is! String)) {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    return AuthenticatedUser.fromApiJson({
      ...user,
      'role': user['role'] ?? 'student',
      'student_profile': profile,
    });
  }

  AuthenticatedUser withProfilePhotoUrl(String? photoUrl) {
    final profile = studentProfile;
    if (profile == null) return this;

    return AuthenticatedUser(
      id: id,
      name: name,
      email: email,
      role: role,
      studentProfile: {...profile, 'profile_photo_url': photoUrl},
    );
  }
}

class CatalogItemImage {
  const CatalogItemImage({
    required this.id,
    required this.url,
    required this.isPrimary,
    required this.sortOrder,
  });

  final String id;
  final String url;
  final bool isPrimary;
  final int sortOrder;

  factory CatalogItemImage.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final url = json['url'];
    final isPrimary = json['is_primary'];
    final sortOrder = json['sort_order'];
    final uri = url is String ? Uri.tryParse(url) : null;

    if ((id is! int && id is! String) ||
        uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        isPrimary is! bool ||
        sortOrder is! int) {
      throw const AuthFailure('Data gambar katalog dari server tidak valid.');
    }

    return CatalogItemImage(
      id: id.toString(),
      url: url,
      isPrimary: isPrimary,
      sortOrder: sortOrder,
    );
  }
}

class ItemCategory {
  const ItemCategory({required this.id, required this.name});

  final String id;
  final String name;

  factory ItemCategory.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    if ((id is! int && id is! String) ||
        json['name'] is! String ||
        json['is_active'] is! bool) {
      throw const AuthFailure('Data kategori dari server tidak valid.');
    }

    return ItemCategory(id: id.toString(), name: json['name'] as String);
  }
}

class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.isActive,
  });

  final String id;
  final String name;
  final String? description;
  final bool isActive;

  factory AdminCategory.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final description = json['description'];
    if ((id is! int && id is! String) ||
        json['name'] is! String ||
        (description != null && description is! String) ||
        json['is_active'] is! bool) {
      throw const AuthFailure('Data kategori admin dari server tidak valid.');
    }

    return AdminCategory(
      id: id.toString(),
      name: json['name'] as String,
      description: description as String?,
      isActive: json['is_active'] as bool,
    );
  }
}

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.ownerId,
    required this.categoryId,
    required this.title,
    required this.description,
    required this.dailyPrice,
    required this.itemCondition,
    required this.conditionNotes,
    required this.listingStatus,
    required this.createdAt,
    required this.updatedAt,
    required this.images,
  });

  final String id;
  final String ownerId;
  final String categoryId;
  final String title;
  final String description;
  final String dailyPrice;
  final String itemCondition;
  final String? conditionNotes;
  final String listingStatus;
  final String createdAt;
  final String updatedAt;
  final List<CatalogItemImage> images;

  factory CatalogItem.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final ownerId = json['owner_id'];
    final categoryId = json['category_id'];
    final conditionNotes = json['condition_notes'];
    final rawImages = json['images'];

    if ((id is! int && id is! String) ||
        (ownerId is! int && ownerId is! String) ||
        (categoryId is! int && categoryId is! String) ||
        json['title'] is! String ||
        json['description'] is! String ||
        json['daily_price'] is! String ||
        json['item_condition'] is! String ||
        (conditionNotes != null && conditionNotes is! String) ||
        json['listing_status'] is! String ||
        json['created_at'] is! String ||
        json['updated_at'] is! String ||
        rawImages is! List) {
      throw const AuthFailure('Data katalog dari server tidak valid.');
    }

    final images = <CatalogItemImage>[];
    for (final rawImage in rawImages) {
      if (rawImage is! Map<String, dynamic>) {
        throw const AuthFailure('Data gambar katalog dari server tidak valid.');
      }
      images.add(CatalogItemImage.fromApiJson(rawImage));
    }

    return CatalogItem(
      id: id.toString(),
      ownerId: ownerId.toString(),
      categoryId: categoryId.toString(),
      title: json['title'] as String,
      description: json['description'] as String,
      dailyPrice: json['daily_price'] as String,
      itemCondition: json['item_condition'] as String,
      conditionNotes: conditionNotes as String?,
      listingStatus: json['listing_status'] as String,
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
      images: List.unmodifiable(images),
    );
  }

  CatalogItemImage? get primaryImage {
    for (final image in images) {
      if (image.isPrimary) return image;
    }
    return images.isEmpty ? null : images.first;
  }
}

class RentalNegotiationSummary {
  const RentalNegotiationSummary({
    required this.proposedDailyPrice,
    required this.status,
  });

  final String proposedDailyPrice;
  final String status;

  factory RentalNegotiationSummary.fromApiJson(Map<String, dynamic> json) {
    final price = json['proposed_daily_price'];
    final status = json['status'];
    if ((price is! String && price is! num) || status is! String) {
      throw const AuthFailure('Data negosiasi dari server tidak valid.');
    }

    return RentalNegotiationSummary(
      proposedDailyPrice: price.toString(),
      status: status,
    );
  }
}

class RentalRequestSummary {
  const RentalRequestSummary({
    required this.id,
    required this.itemTitle,
    required this.ownerName,
    required this.borrowerName,
    required this.status,
    required this.latestNegotiation,
  });

  final String id;
  final String? itemTitle;
  final String? ownerName;
  final String? borrowerName;
  final String status;
  final RentalNegotiationSummary? latestNegotiation;

  factory RentalRequestSummary.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final status = json['status'];
    final rawItem = json['item'];
    final rawOwner = json['owner'];
    final rawBorrower = json['borrower'];
    final rawLatestNegotiation = json['latest_negotiation'];

    if ((id is! int && id is! String) ||
        status is! String ||
        !json.containsKey('item') ||
        !json.containsKey('owner') ||
        !json.containsKey('borrower') ||
        !json.containsKey('latest_negotiation') ||
        (rawItem != null && rawItem is! Map<String, dynamic>) ||
        (rawOwner != null && rawOwner is! Map<String, dynamic>) ||
        (rawBorrower != null && rawBorrower is! Map<String, dynamic>) ||
        (rawLatestNegotiation != null &&
            rawLatestNegotiation is! Map<String, dynamic>)) {
      throw const AuthFailure('Data pengajuan dari server tidak valid.');
    }

    final itemTitle = rawItem == null
        ? null
        : (rawItem as Map<String, dynamic>)['title'];
    final ownerName = rawOwner == null
        ? null
        : (rawOwner as Map<String, dynamic>)['name'];
    final borrowerName = rawBorrower == null
        ? null
        : (rawBorrower as Map<String, dynamic>)['name'];

    if ((itemTitle != null && itemTitle is! String) ||
        (ownerName != null && ownerName is! String) ||
        (borrowerName != null && borrowerName is! String)) {
      throw const AuthFailure('Data pengajuan dari server tidak valid.');
    }

    final latestNegotiation = rawLatestNegotiation == null
        ? null
        : RentalNegotiationSummary.fromApiJson(
            rawLatestNegotiation as Map<String, dynamic>,
          );

    return RentalRequestSummary(
      id: id.toString(),
      itemTitle: itemTitle as String?,
      ownerName: ownerName as String?,
      borrowerName: borrowerName as String?,
      status: status,
      latestNegotiation: latestNegotiation,
    );
  }
}

class RentalRequestParty {
  const RentalRequestParty({required this.id, required this.name});

  final String id;
  final String name;

  factory RentalRequestParty.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if ((id is! int && id is! String) || name is! String) {
      throw const AuthFailure('Data pihak pengajuan dari server tidak valid.');
    }

    return RentalRequestParty(id: id.toString(), name: name);
  }
}

class RentalRequestItemDetails {
  const RentalRequestItemDetails({
    required this.id,
    required this.ownerId,
    required this.categoryId,
    required this.title,
    required this.description,
    required this.dailyPrice,
    required this.itemCondition,
    required this.conditionNotes,
    required this.listingStatus,
  });

  final String id;
  final String ownerId;
  final String categoryId;
  final String title;
  final String description;
  final String dailyPrice;
  final String itemCondition;
  final String? conditionNotes;
  final String listingStatus;

  factory RentalRequestItemDetails.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final ownerId = json['owner_id'];
    final categoryId = json['category_id'];
    final conditionNotes = json['condition_notes'];
    final dailyPrice = json['daily_price'];
    if ((id is! int && id is! String) ||
        (ownerId is! int && ownerId is! String) ||
        (categoryId is! int && categoryId is! String) ||
        json['title'] is! String ||
        json['description'] is! String ||
        (dailyPrice is! String && dailyPrice is! num) ||
        json['item_condition'] is! String ||
        (conditionNotes != null && conditionNotes is! String) ||
        json['listing_status'] is! String) {
      throw const AuthFailure('Data barang pengajuan dari server tidak valid.');
    }

    return RentalRequestItemDetails(
      id: id.toString(),
      ownerId: ownerId.toString(),
      categoryId: categoryId.toString(),
      title: json['title'] as String,
      description: json['description'] as String,
      dailyPrice: dailyPrice.toString(),
      itemCondition: json['item_condition'] as String,
      conditionNotes: conditionNotes as String?,
      listingStatus: json['listing_status'] as String,
    );
  }
}

class RentalNegotiationDetails {
  const RentalNegotiationDetails({
    required this.id,
    required this.requestId,
    required this.proposerId,
    required this.proposedDailyPrice,
    required this.proposedStartAt,
    required this.proposedDueAt,
    required this.message,
    required this.status,
    required this.respondedBy,
    required this.respondedAt,
  });

  final String id;
  final String requestId;
  final String proposerId;
  final String proposedDailyPrice;
  final DateTime proposedStartAt;
  final DateTime proposedDueAt;
  final String? message;
  final String status;
  final String? respondedBy;
  final DateTime? respondedAt;

  factory RentalNegotiationDetails.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final requestId = json['request_id'];
    final proposerId = json['proposer_id'];
    final dailyPrice = json['proposed_daily_price'];
    final startAt = json['proposed_start_at'];
    final dueAt = json['proposed_due_at'];
    final message = json['message'];
    final status = json['status'];
    final respondedBy = json['responded_by'];
    final respondedAt = json['responded_at'];
    if ((id is! int && id is! String) ||
        (requestId is! int && requestId is! String) ||
        (proposerId is! int && proposerId is! String) ||
        (dailyPrice is! String && dailyPrice is! num) ||
        startAt is! String ||
        dueAt is! String ||
        (message != null && message is! String) ||
        status is! String ||
        (respondedBy != null &&
            respondedBy is! int &&
            respondedBy is! String) ||
        (respondedAt != null && respondedAt is! String)) {
      throw const AuthFailure('Data negosiasi dari server tidak valid.');
    }

    return RentalNegotiationDetails(
      id: id.toString(),
      requestId: requestId.toString(),
      proposerId: proposerId.toString(),
      proposedDailyPrice: dailyPrice.toString(),
      proposedStartAt: _parseApiDateTime(startAt),
      proposedDueAt: _parseApiDateTime(dueAt),
      message: message as String?,
      status: status,
      respondedBy: respondedBy?.toString(),
      respondedAt: respondedAt == null ? null : _parseApiDateTime(respondedAt),
    );
  }
}

class RentalNegotiationActionAvailability {
  const RentalNegotiationActionAvailability({
    required this.canAccept,
    required this.canCounter,
    required this.canReject,
  });

  final bool canAccept;
  final bool canCounter;
  final bool canReject;
}

class RentalRequestDetails {
  const RentalRequestDetails({
    required this.id,
    required this.itemId,
    required this.borrowerId,
    required this.requestMessage,
    required this.status,
    required this.cancelledAt,
    required this.createdAt,
    required this.item,
    required this.owner,
    required this.borrower,
    required this.negotiations,
  });

  final String id;
  final String itemId;
  final String borrowerId;
  final String? requestMessage;
  final String status;
  final DateTime? cancelledAt;
  final DateTime createdAt;
  final RentalRequestItemDetails item;
  final RentalRequestParty owner;
  final RentalRequestParty borrower;
  final List<RentalNegotiationDetails> negotiations;

  RentalNegotiationActionAvailability actionsFor({
    required String currentUserId,
    required String? currentUserRole,
  }) {
    final pending = negotiations
        .where((negotiation) => negotiation.status == 'pending')
        .toList(growable: false);
    final isRequestActive = status == 'pending' || status == 'negotiating';
    final isParty = currentUserId == owner.id || currentUserId == borrower.id;
    final canRespond =
        currentUserRole == 'student' &&
        isRequestActive &&
        isParty &&
        pending.length == 1 &&
        pending.single.requestId == id &&
        pending.single.proposerId != currentUserId;

    return RentalNegotiationActionAvailability(
      canAccept: canRespond,
      canCounter: canRespond,
      canReject: canRespond && currentUserId == owner.id,
    );
  }

  factory RentalRequestDetails.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final itemId = json['item_id'];
    final borrowerId = json['borrower_id'];
    final requestMessage = json['request_message'];
    final status = json['status'];
    final cancelledAt = json['cancelled_at'];
    final createdAt = json['created_at'];
    final rawItem = json['item'];
    final rawOwner = json['owner'];
    final rawBorrower = json['borrower'];
    final rawNegotiations = json['negotiations'];

    if ((id is! int && id is! String) ||
        (itemId is! int && itemId is! String) ||
        (borrowerId is! int && borrowerId is! String) ||
        (requestMessage != null && requestMessage is! String) ||
        status is! String ||
        (cancelledAt != null && cancelledAt is! String) ||
        createdAt is! String ||
        rawItem is! Map<String, dynamic> ||
        rawOwner is! Map<String, dynamic> ||
        rawBorrower is! Map<String, dynamic> ||
        rawNegotiations is! List) {
      throw const AuthFailure('Data detail pengajuan dari server tidak valid.');
    }

    final item = RentalRequestItemDetails.fromApiJson(rawItem);
    final owner = RentalRequestParty.fromApiJson(rawOwner);
    final borrower = RentalRequestParty.fromApiJson(rawBorrower);
    if (item.id != itemId.toString() ||
        owner.id != item.ownerId ||
        borrower.id != borrowerId.toString()) {
      throw const AuthFailure('Data detail pengajuan dari server tidak valid.');
    }

    final negotiations = <RentalNegotiationDetails>[];
    for (final rawNegotiation in rawNegotiations) {
      if (rawNegotiation is! Map<String, dynamic>) {
        throw const AuthFailure('Data negosiasi dari server tidak valid.');
      }
      final negotiation = RentalNegotiationDetails.fromApiJson(rawNegotiation);
      if (negotiation.requestId != id.toString()) {
        throw const AuthFailure('Data negosiasi dari server tidak valid.');
      }
      negotiations.add(negotiation);
    }

    return RentalRequestDetails(
      id: id.toString(),
      itemId: itemId.toString(),
      borrowerId: borrowerId.toString(),
      requestMessage: requestMessage as String?,
      status: status,
      cancelledAt: cancelledAt == null ? null : _parseApiDateTime(cancelledAt),
      createdAt: _parseApiDateTime(createdAt),
      item: item,
      owner: owner,
      borrower: borrower,
      negotiations: List.unmodifiable(negotiations),
    );
  }
}

class RentalTransactionDetails {
  const RentalTransactionDetails({
    required this.id,
    required this.requestId,
    required this.acceptedNegotiationId,
    required this.itemId,
    required this.ownerId,
    required this.borrowerId,
    required this.agreedDailyPrice,
    required this.totalPrice,
    required this.startAt,
    required this.dueAt,
    required this.ownerHandoverConfirmedAt,
    required this.borrowerReceivedConfirmedAt,
    required this.borrowerReturnedAt,
    required this.ownerReturnReceivedAt,
    required this.status,
    required this.overdueAt,
    required this.completedAt,
    required this.item,
    required this.owner,
    required this.borrower,
  });

  final String id;
  final String requestId;
  final String acceptedNegotiationId;
  final String itemId;
  final String ownerId;
  final String borrowerId;
  final String agreedDailyPrice;
  final String totalPrice;
  final DateTime startAt;
  final DateTime dueAt;
  final DateTime? ownerHandoverConfirmedAt;
  final DateTime? borrowerReceivedConfirmedAt;
  final DateTime? borrowerReturnedAt;
  final DateTime? ownerReturnReceivedAt;
  final String status;
  final DateTime? overdueAt;
  final DateTime? completedAt;
  final CatalogItem? item;
  final RentalRequestParty? owner;
  final RentalRequestParty? borrower;

  factory RentalTransactionDetails.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final requestId = json['request_id'];
    final acceptedNegotiationId = json['accepted_negotiation_id'];
    final itemId = json['item_id'];
    final ownerId = json['owner_id'];
    final borrowerId = json['borrower_id'];
    final agreedDailyPrice = json['agreed_daily_price'];
    final totalPrice = json['total_price'];
    final startAt = json['start_at'];
    final dueAt = json['due_at'];
    final status = json['status'];
    final rawItem = json['item'];
    final rawOwner = json['owner'];
    final rawBorrower = json['borrower'];

    bool isId(Object? value) => value is int || value is String;
    bool isOptionalDate(Object? value) => value == null || value is String;

    if (!isId(id) ||
        !isId(requestId) ||
        !isId(acceptedNegotiationId) ||
        !isId(itemId) ||
        !isId(ownerId) ||
        !isId(borrowerId) ||
        (agreedDailyPrice is! String && agreedDailyPrice is! num) ||
        (totalPrice is! String && totalPrice is! num) ||
        startAt is! String ||
        dueAt is! String ||
        status is! String ||
        !json.containsKey('owner_handover_confirmed_at') ||
        !json.containsKey('borrower_received_confirmed_at') ||
        !json.containsKey('borrower_returned_at') ||
        !json.containsKey('owner_return_received_at') ||
        !json.containsKey('overdue_at') ||
        !json.containsKey('completed_at') ||
        !json.containsKey('item') ||
        !json.containsKey('owner') ||
        !json.containsKey('borrower') ||
        !isOptionalDate(json['owner_handover_confirmed_at']) ||
        !isOptionalDate(json['borrower_received_confirmed_at']) ||
        !isOptionalDate(json['borrower_returned_at']) ||
        !isOptionalDate(json['owner_return_received_at']) ||
        !isOptionalDate(json['overdue_at']) ||
        !isOptionalDate(json['completed_at']) ||
        (rawItem != null && rawItem is! Map<String, dynamic>) ||
        (rawOwner != null && rawOwner is! Map<String, dynamic>) ||
        (rawBorrower != null && rawBorrower is! Map<String, dynamic>)) {
      throw const AuthFailure('Data transaksi dari server tidak valid.');
    }

    final item = rawItem == null
        ? null
        : CatalogItem.fromApiJson(rawItem as Map<String, dynamic>);
    final owner = rawOwner == null
        ? null
        : RentalRequestParty.fromApiJson(rawOwner as Map<String, dynamic>);
    final borrower = rawBorrower == null
        ? null
        : RentalRequestParty.fromApiJson(rawBorrower as Map<String, dynamic>);
    final transactionId = id.toString();
    final transactionItemId = itemId.toString();
    final transactionOwnerId = ownerId.toString();
    final transactionBorrowerId = borrowerId.toString();

    if ((item != null && item.id != transactionItemId) ||
        (owner != null && owner.id != transactionOwnerId) ||
        (borrower != null && borrower.id != transactionBorrowerId)) {
      throw const AuthFailure('Data transaksi dari server tidak valid.');
    }

    DateTime? parseOptionalDate(Object? value) =>
        value == null ? null : _parseApiDateTime(value as String);

    return RentalTransactionDetails(
      id: transactionId,
      requestId: requestId.toString(),
      acceptedNegotiationId: acceptedNegotiationId.toString(),
      itemId: transactionItemId,
      ownerId: transactionOwnerId,
      borrowerId: transactionBorrowerId,
      agreedDailyPrice: agreedDailyPrice.toString(),
      totalPrice: totalPrice.toString(),
      startAt: _parseApiDateTime(startAt),
      dueAt: _parseApiDateTime(dueAt),
      ownerHandoverConfirmedAt: parseOptionalDate(
        json['owner_handover_confirmed_at'],
      ),
      borrowerReceivedConfirmedAt: parseOptionalDate(
        json['borrower_received_confirmed_at'],
      ),
      borrowerReturnedAt: parseOptionalDate(json['borrower_returned_at']),
      ownerReturnReceivedAt: parseOptionalDate(
        json['owner_return_received_at'],
      ),
      status: status,
      overdueAt: parseOptionalDate(json['overdue_at']),
      completedAt: parseOptionalDate(json['completed_at']),
      item: item,
      owner: owner,
      borrower: borrower,
    );
  }
}

class RentalPayment {
  const RentalPayment({
    required this.id,
    required this.transactionId,
    required this.extensionId,
    required this.reportedBy,
    required this.paymentMethod,
    required this.paymentType,
    required this.amount,
    required this.paymentNote,
    required this.paymentStatus,
    required this.reportedAt,
    required this.confirmedAt,
    required this.rejectedAt,
    required this.rejectionNote,
    required this.hasProof,
    required this.proofUrl,
  });

  final String id;
  final String transactionId;
  final String? extensionId;
  final String reportedBy;
  final String paymentMethod;
  final String paymentType;
  final String amount;
  final String? paymentNote;
  final String paymentStatus;
  final DateTime? reportedAt;
  final DateTime? confirmedAt;
  final DateTime? rejectedAt;
  final String? rejectionNote;
  final bool hasProof;
  final String? proofUrl;

  factory RentalPayment.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final transactionId = json['transaction_id'];
    final extensionId = json['extension_id'];
    final reportedBy = json['reported_by'];
    final amount = json['amount'];
    final paymentNote = json['payment_note'];
    final rejectionNote = json['rejection_note'];
    final proofUrl = json['proof_url'];
    final reportedAt = json['reported_at'];
    final confirmedAt = json['confirmed_at'];
    final rejectedAt = json['rejected_at'];

    bool isId(Object? value) => value is int || value is String;
    bool isOptionalString(Object? value) => value == null || value is String;
    bool isOptionalDate(Object? value) => value == null || value is String;

    if (!isId(id) ||
        !isId(transactionId) ||
        !json.containsKey('extension_id') ||
        (extensionId != null && !isId(extensionId)) ||
        !isId(reportedBy) ||
        (amount is! String && amount is! num) ||
        json['payment_method'] is! String ||
        json['payment_type'] is! String ||
        json['payment_status'] is! String ||
        !isOptionalString(paymentNote) ||
        !isOptionalString(rejectionNote) ||
        !isOptionalString(proofUrl) ||
        !isOptionalDate(reportedAt) ||
        !isOptionalDate(confirmedAt) ||
        !isOptionalDate(rejectedAt) ||
        json['has_proof'] is! bool ||
        (json['has_proof'] == true && proofUrl is! String)) {
      throw const AuthFailure('Data pembayaran dari server tidak valid.');
    }

    return RentalPayment(
      id: id.toString(),
      transactionId: transactionId.toString(),
      extensionId: extensionId?.toString(),
      reportedBy: reportedBy.toString(),
      paymentMethod: json['payment_method'] as String,
      paymentType: json['payment_type'] as String,
      amount: amount.toString(),
      paymentNote: paymentNote as String?,
      paymentStatus: json['payment_status'] as String,
      reportedAt: reportedAt == null
          ? null
          : _parseApiDateTime(reportedAt as String),
      confirmedAt: confirmedAt == null
          ? null
          : _parseApiDateTime(confirmedAt as String),
      rejectedAt: rejectedAt == null
          ? null
          : _parseApiDateTime(rejectedAt as String),
      rejectionNote: rejectionNote as String?,
      hasProof: json['has_proof'] as bool,
      proofUrl: proofUrl as String?,
    );
  }
}

class RentalExtensionDetails {
  const RentalExtensionDetails({
    required this.id,
    required this.transactionId,
    required this.proposerId,
    required this.previousExtensionId,
    required this.previousDueAt,
    required this.proposedDueAt,
    required this.proposedFee,
    required this.message,
    required this.status,
    required this.respondedBy,
    required this.respondedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String transactionId;
  final String proposerId;
  final String? previousExtensionId;
  final DateTime previousDueAt;
  final DateTime proposedDueAt;
  final String proposedFee;
  final String? message;
  final String status;
  final String? respondedBy;
  final DateTime? respondedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory RentalExtensionDetails.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final transactionId = json['transaction_id'];
    final proposerId = json['proposer_id'];
    final previousExtensionId = json['previous_extension_id'];
    final previousDueAt = json['previous_due_at'];
    final proposedDueAt = json['proposed_due_at'];
    final proposedFee = json['proposed_fee'];
    final message = json['message'];
    final status = json['status'];
    final respondedBy = json['responded_by'];
    final respondedAt = json['responded_at'];
    final createdAt = json['created_at'];
    final updatedAt = json['updated_at'];

    bool isId(Object? value) => value is int || value is String;
    bool isOptionalId(Object? value) => value == null || isId(value);
    bool isOptionalString(Object? value) => value == null || value is String;
    bool isOptionalDate(Object? value) => value == null || value is String;

    if (!isId(id) ||
        !isId(transactionId) ||
        !isId(proposerId) ||
        !json.containsKey('previous_extension_id') ||
        !isOptionalId(previousExtensionId) ||
        previousDueAt is! String ||
        proposedDueAt is! String ||
        (proposedFee is! String && proposedFee is! num) ||
        !isOptionalString(message) ||
        status is! String ||
        !json.containsKey('responded_by') ||
        !isOptionalId(respondedBy) ||
        !json.containsKey('responded_at') ||
        !isOptionalDate(respondedAt) ||
        createdAt is! String ||
        updatedAt is! String) {
      throw const AuthFailure('Data extension dari server tidak valid.');
    }

    return RentalExtensionDetails(
      id: id.toString(),
      transactionId: transactionId.toString(),
      proposerId: proposerId.toString(),
      previousExtensionId: previousExtensionId?.toString(),
      previousDueAt: _parseApiDateTime(previousDueAt),
      proposedDueAt: _parseApiDateTime(proposedDueAt),
      proposedFee: proposedFee.toString(),
      message: message as String?,
      status: status,
      respondedBy: respondedBy?.toString(),
      respondedAt: respondedAt == null
          ? null
          : _parseApiDateTime(respondedAt as String),
      createdAt: _parseApiDateTime(createdAt),
      updatedAt: _parseApiDateTime(updatedAt),
    );
  }
}

class PaymentProofFile {
  const PaymentProofFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

class ProfilePhotoMutationResult {
  const ProfilePhotoMutationResult({required this.photoUrl, this.warning});

  final String? photoUrl;
  final String? warning;
}

class RentalPaymentProof {
  const RentalPaymentProof({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

DateTime _parseApiDateTime(String value) {
  try {
    return DateTime.parse(value);
  } on FormatException {
    throw const AuthFailure('Data waktu dari server tidak valid.');
  }
}

class AuthService {
  AuthService({
    http.Client? client,
    SessionTokenStore? tokenStore,
    String baseUrl = apiBaseUrl,
  }) : _client = client ?? http.Client(),
       _tokenStore = tokenStore ?? SecureSessionTokenStore(),
       _baseUrl = _normalizeBaseUrl(baseUrl);

  final http.Client _client;
  final SessionTokenStore _tokenStore;
  final String _baseUrl;
  String? _activeToken;

  String get broadcastingAuthUrl {
    final apiUri = Uri.parse(_baseUrl);
    final segments = apiUri.pathSegments.toList();
    if (segments.isNotEmpty && segments.last == 'api') {
      segments.removeLast();
    }
    return apiUri
        .replace(
          pathSegments: [...segments, 'broadcasting', 'auth'],
          query: null,
          fragment: null,
        )
        .toString();
  }

  Future<Map<String, String>> conversationAuthorizationHeaders() async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  static String _normalizeBaseUrl(String baseUrl) {
    final normalized = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(baseUrl, 'baseUrl', 'Must be an absolute URL.');
    }
    return normalized;
  }

  Future<AuthenticatedUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode, loginRequest: true);
    }

    final payload = _decodeObject(response.body);
    final token = payload['token'];
    if (token is! String ||
        token.isEmpty ||
        payload['token_type'] != 'Bearer') {
      throw const AuthFailure('Respons login dari server tidak valid.');
    }

    final user = await _loadUser(token);
    await _tokenStore.write(token);
    _activeToken = token;

    return user;
  }

  Future<ProfilePhotoMutationResult> uploadProfilePhoto(
    PaymentProofFile photo,
  ) async {
    final extension = photo.name.split('.').last.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
      throw const AuthFailure('Format foto harus JPG, JPEG, atau PNG.');
    }
    if (photo.bytes.length > 5 * 1024 * 1024) {
      throw const AuthFailure('Ukuran foto maksimal 5 MB.');
    }

    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request =
        http.MultipartRequest('POST', Uri.parse('$_baseUrl/user/profile/photo'))
          ..followRedirects = false
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          })
          ..files.add(
            http.MultipartFile.fromBytes(
              'photo',
              photo.bytes,
              filename: photo.name,
            ),
          );
    final response = await _sendMultipart(request);
    if (response.statusCode != 200) {
      throw _profilePhotoFailure(response);
    }

    final payload = _decodeObject(response.body);
    final data = payload['data'];
    if (data is! Map<String, dynamic> ||
        !data.containsKey('profile_photo_url')) {
      throw const AuthFailure('Respons foto profil dari server tidak valid.');
    }
    final photoUrl = data['profile_photo_url'];
    final warning = payload['warning'];
    if (photoUrl is! String || (warning != null && warning is! String)) {
      throw const AuthFailure('Respons foto profil dari server tidak valid.');
    }
    _protectedImageUri(
      photoUrl,
      'URL foto profil berada di origin yang tidak diizinkan.',
    );
    return ProfilePhotoMutationResult(
      photoUrl: photoUrl,
      warning: warning as String?,
    );
  }

  Future<Uint8List> loadProfilePhoto(String photoUrl) async {
    final imageUri = _protectedImageUri(
      photoUrl,
      'URL foto profil berada di origin yang tidak diizinkan.',
    );
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request = http.Request('GET', imageUri)
      ..followRedirects = false
      ..headers.addAll({'Accept': 'image/*', 'Authorization': 'Bearer $token'});
    final response = await _sendStreamed(request);
    if (response.statusCode != 200) {
      throw _profilePhotoFailure(response);
    }

    return response.bodyBytes;
  }

  Future<ProfilePhotoMutationResult> deleteProfilePhoto() async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('DELETE', '/user/profile/photo', token: token);
    if (response.statusCode != 200) {
      throw _profilePhotoFailure(response);
    }

    final payload = _decodeObject(response.body);
    final data = payload['data'];
    if (data is! Map<String, dynamic> ||
        !data.containsKey('profile_photo_url')) {
      throw const AuthFailure('Respons foto profil dari server tidak valid.');
    }
    final photoUrl = data['profile_photo_url'];
    final warning = payload['warning'];
    if (photoUrl != null || (warning != null && warning is! String)) {
      throw const AuthFailure('Respons foto profil dari server tidak valid.');
    }

    return ProfilePhotoMutationResult(
      photoUrl: null,
      warning: warning as String?,
    );
  }

  Future<AuthenticatedUser> register({
    required StudentRegistration registration,
  }) async {
    final response = await _send(
      'POST',
      '/auth/register',
      body: registration.toRequestBody(),
    );
    if (response.statusCode != 201) {
      throw _failureForStatus(response.statusCode, registrationRequest: true);
    }

    final payload = _decodeObject(response.body);
    final token = payload['token'];
    if (token is! String ||
        token.isEmpty ||
        payload['token_type'] != 'Bearer') {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    final user = AuthenticatedUser.fromRegistrationResponse(payload);
    await _tokenStore.write(token);
    _activeToken = token;

    return user;
  }

  Future<AuthenticatedUser> _loadUser(String token) async {
    final response = await _send('GET', '/user', token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    return AuthenticatedUser.fromApiJson(_decodeObject(response.body));
  }

  Future<AuthenticatedUser?> restoreSession() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) {
      return null;
    }

    final response = await _send('GET', '/user', token: token);
    if (response.statusCode == 401 || response.statusCode == 403) {
      await _tokenStore.delete();
      _activeToken = null;
      return null;
    }
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final user = AuthenticatedUser.fromApiJson(_decodeObject(response.body));
    _activeToken = token;
    return user;
  }

  Future<List<CatalogItem>> loadItems({String? search}) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final normalizedSearch = search?.trim();
    final path = normalizedSearch == null || normalizedSearch.isEmpty
        ? '/items'
        : Uri(
            path: '/items',
            queryParameters: {'search': normalizedSearch},
          ).toString();
    final response = await _send('GET', path, token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawItems = payload['data'];
    if (rawItems is! List) {
      throw const AuthFailure('Data katalog dari server tidak valid.');
    }

    final items = <CatalogItem>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map<String, dynamic>) {
        throw const AuthFailure('Data katalog dari server tidak valid.');
      }
      items.add(CatalogItem.fromApiJson(rawItem));
    }

    return List.unmodifiable(items);
  }

  Future<List<CatalogItem>> loadMyItems() async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('GET', '/my/items', token: token);
    if (response.statusCode != 200) {
      throw _itemFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawItems = payload['data'];
    if (rawItems is! List) {
      throw const AuthFailure('Data barang milik Anda tidak valid.');
    }

    final items = <CatalogItem>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map<String, dynamic>) {
        throw const AuthFailure('Data barang milik Anda tidak valid.');
      }
      items.add(CatalogItem.fromApiJson(rawItem));
    }

    return List.unmodifiable(items);
  }

  Future<List<ItemCategory>> loadItemCategories() async {
    final response = await _send('GET', '/categories');
    if (response.statusCode != 200) {
      throw _itemFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawCategories = payload['data'];
    if (rawCategories is! List) {
      throw const AuthFailure('Data kategori dari server tidak valid.');
    }

    final categories = <ItemCategory>[];
    for (final rawCategory in rawCategories) {
      if (rawCategory is! Map<String, dynamic>) {
        throw const AuthFailure('Data kategori dari server tidak valid.');
      }
      categories.add(ItemCategory.fromApiJson(rawCategory));
    }

    return List.unmodifiable(categories);
  }

  Future<List<AdminCategory>> loadAdminCategories() async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('GET', '/admin/categories', token: token);
    if (response.statusCode != 200) {
      throw _adminCategoryFailure(response);
    }

    final rawCategories = _decodeObject(response.body)['data'];
    if (rawCategories is! List) {
      throw const AuthFailure('Data kategori admin dari server tidak valid.');
    }

    return List.unmodifiable(
      rawCategories.map((rawCategory) {
        if (rawCategory is! Map<String, dynamic>) {
          throw const AuthFailure(
            'Data kategori admin dari server tidak valid.',
          );
        }
        return AdminCategory.fromApiJson(rawCategory);
      }),
    );
  }

  Future<AdminCategory> createAdminCategory({
    required String name,
    required String? description,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'POST',
      '/admin/categories',
      token: token,
      body: {'name': name, 'description': description},
    );
    if (response.statusCode != 201) {
      throw _adminCategoryFailure(response);
    }
    return _adminCategoryFromResponse(response);
  }

  Future<AdminCategory> updateAdminCategory({
    required String categoryId,
    required String name,
    required String? description,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/admin/categories/${Uri.encodeComponent(categoryId)}',
      token: token,
      body: {'name': name, 'description': description},
    );
    if (response.statusCode != 200) {
      throw _adminCategoryFailure(response);
    }
    return _adminCategoryFromResponse(response);
  }

  Future<AdminCategory> updateAdminCategoryStatus({
    required String categoryId,
    required bool isActive,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/admin/categories/${Uri.encodeComponent(categoryId)}/status',
      token: token,
      body: {'is_active': isActive},
    );
    if (response.statusCode != 200) {
      throw _adminCategoryFailure(response);
    }
    return _adminCategoryFromResponse(response);
  }

  AdminCategory _adminCategoryFromResponse(http.Response response) {
    final rawCategory = _decodeObject(response.body)['data'];
    if (rawCategory is! Map<String, dynamic>) {
      throw const AuthFailure('Data kategori admin dari server tidak valid.');
    }
    return AdminCategory.fromApiJson(rawCategory);
  }

  Future<CatalogItem> createItem({
    required String categoryId,
    required String title,
    required String description,
    required String dailyPrice,
    required String itemCondition,
    required String? conditionNotes,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'POST',
      '/items',
      token: token,
      body: {
        'category_id': categoryId,
        'title': title,
        'description': description,
        'daily_price': dailyPrice,
        'item_condition': itemCondition,
        'condition_notes': conditionNotes,
      },
    );
    if (response.statusCode != 201) {
      throw _itemFailure(response);
    }

    return _itemFromResponse(response);
  }

  Future<CatalogItem> updateItem({
    required String itemId,
    required String? categoryId,
    required String title,
    required String description,
    required String dailyPrice,
    required String itemCondition,
    required String? conditionNotes,
    required String listingStatus,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final body = <String, dynamic>{
      'title': title,
      'description': description,
      'daily_price': dailyPrice,
      'item_condition': itemCondition,
      'condition_notes': conditionNotes,
      'listing_status': listingStatus,
    };
    if (categoryId != null) {
      body['category_id'] = categoryId;
    }

    final response = await _send(
      'PATCH',
      '/items/${Uri.encodeComponent(itemId)}',
      token: token,
      body: body,
    );
    if (response.statusCode != 200) {
      throw _itemFailure(response);
    }

    return _itemFromResponse(response);
  }

  Future<void> deleteItem(String itemId) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'DELETE',
      '/items/${Uri.encodeComponent(itemId)}',
      token: token,
    );
    if (response.statusCode != 204) {
      throw _itemFailure(response);
    }
  }

  Future<List<CatalogItemImage>> uploadItemImages({
    required String itemId,
    required List<PaymentProofFile> images,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('$_baseUrl/items/${Uri.encodeComponent(itemId)}/images'),
          )
          ..followRedirects = false
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          });

    for (final image in images) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'images[]',
          image.bytes,
          filename: image.name,
        ),
      );
    }

    final response = await _sendMultipart(request);
    if (response.statusCode != 201) {
      throw _itemFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawImages = payload['data'];
    if (rawImages is! List) {
      throw const AuthFailure('Data foto barang dari server tidak valid.');
    }
    return List.unmodifiable(
      rawImages.map((rawImage) {
        if (rawImage is! Map<String, dynamic>) {
          throw const AuthFailure('Data foto barang dari server tidak valid.');
        }
        return CatalogItemImage.fromApiJson(rawImage);
      }),
    );
  }

  Future<void> deleteItemImage({
    required String itemId,
    required String imageId,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'DELETE',
      '/items/${Uri.encodeComponent(itemId)}'
          '/images/${Uri.encodeComponent(imageId)}',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _itemFailure(response);
    }
  }

  Future<CatalogItemImage> setPrimaryItemImage({
    required String itemId,
    required String imageId,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/items/${Uri.encodeComponent(itemId)}'
          '/images/${Uri.encodeComponent(imageId)}/primary',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _itemFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawImage = payload['data'];
    if (rawImage is! Map<String, dynamic>) {
      throw const AuthFailure('Data foto barang dari server tidak valid.');
    }
    return CatalogItemImage.fromApiJson(rawImage);
  }

  CatalogItem _itemFromResponse(http.Response response) {
    final payload = _decodeObject(response.body);
    final rawItem = payload['data'];
    if (rawItem is! Map<String, dynamic>) {
      throw const AuthFailure('Data barang dari server tidak valid.');
    }
    return CatalogItem.fromApiJson(rawItem);
  }

  AuthFailure _itemFailure(http.Response response) {
    return switch (response.statusCode) {
      401 => const AuthFailure('Sesi tidak valid. Silakan masuk kembali.'),
      403 => const AuthFailure('Aksi pengelolaan barang tidak diizinkan.'),
      404 => const AuthFailure('Barang atau kategori tidak ditemukan.'),
      422 => const AuthFailure('Periksa kembali data barang yang dimasukkan.'),
      >= 500 => const AuthFailure('Server sedang bermasalah. Coba lagi nanti.'),
      _ => const AuthFailure('Permintaan barang tidak dapat diproses.'),
    };
  }

  AuthFailure _adminCategoryFailure(http.Response response) {
    final payload = _tryDecodeObject(response.body);
    final message = payload?['message'];
    final responseMessage = message is String && message.trim().isNotEmpty
        ? message
        : null;

    return switch (response.statusCode) {
      401 => const AuthFailure('Sesi tidak valid. Silakan masuk kembali.'),
      403 => AuthFailure(
        responseMessage ?? 'Akses pengelolaan kategori ditolak.',
      ),
      404 => AuthFailure(responseMessage ?? 'Kategori tidak ditemukan.'),
      422 => AuthFailure(
        _firstValidationError(payload) ??
            (responseMessage == 'The given data was invalid.'
                ? null
                : responseMessage) ??
            'Periksa kembali nama dan deskripsi kategori.',
      ),
      >= 500 => const AuthFailure('Server sedang bermasalah. Coba lagi nanti.'),
      _ => AuthFailure(responseMessage ?? 'Kategori tidak dapat diproses.'),
    };
  }

  Future<List<AppNotification>> loadNotifications() async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('GET', '/notifications', token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawNotifications = payload['data'];
    if (rawNotifications is! List) {
      throw const AuthFailure('Data notifikasi dari server tidak valid.');
    }

    final notifications = <AppNotification>[];
    for (final rawNotification in rawNotifications) {
      if (rawNotification is! Map<String, dynamic>) {
        throw const AuthFailure('Data notifikasi dari server tidak valid.');
      }
      notifications.add(AppNotification.fromApiJson(rawNotification));
    }

    return List.unmodifiable(notifications);
  }

  Future<AppNotification> markNotificationAsRead(String notificationId) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/notifications/${Uri.encodeComponent(notificationId)}/read',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final notification = AppNotification.fromApiJson(
      _decodeObject(response.body),
    );
    if (notification.id != notificationId || notification.isUnread) {
      throw const AuthFailure('Data notifikasi dari server tidak valid.');
    }

    return notification;
  }

  Future<List<RentalRequestSummary>> loadMyRentalRequests() {
    return _loadRentalRequests('/my/rental-requests');
  }

  Future<List<RentalRequestSummary>> loadIncomingRentalRequests() {
    return _loadRentalRequests('/incoming/rental-requests');
  }

  Future<List<RentalTransactionDetails>> loadMyRentalTransactions() {
    return _loadRentalTransactions('/my/rental-transactions');
  }

  Future<List<RentalTransactionDetails>> loadIncomingRentalTransactions() {
    return _loadRentalTransactions('/incoming/rental-transactions');
  }

  Future<RentalTransactionDetails> loadRentalTransactionDetails(
    String transactionId,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      '/rental-transactions/${Uri.encodeComponent(transactionId)}',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawTransaction = payload['data'];
    if (rawTransaction is! Map<String, dynamic>) {
      throw const AuthFailure('Data detail transaksi dari server tidak valid.');
    }

    final transaction = RentalTransactionDetails.fromApiJson(rawTransaction);
    if (transaction.id != transactionId) {
      throw const AuthFailure('Data detail transaksi dari server tidak valid.');
    }
    return transaction;
  }

  Future<void> confirmOwnerHandover(String transactionId) {
    return _sendRentalTransactionAction(
      transactionId,
      'handover/owner-confirm',
    );
  }

  Future<void> confirmBorrowerReceipt(String transactionId) {
    return _sendRentalTransactionAction(
      transactionId,
      'handover/borrower-confirm',
    );
  }

  Future<void> confirmBorrowerReturn(String transactionId) {
    return _sendRentalTransactionAction(
      transactionId,
      'return/borrower-confirm',
    );
  }

  Future<void> confirmOwnerReturn(String transactionId) {
    return _sendRentalTransactionAction(transactionId, 'return/owner-confirm');
  }

  Future<void> _sendRentalTransactionAction(
    String transactionId,
    String action,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/rental-transactions/${Uri.encodeComponent(transactionId)}/$action',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }
  }

  Future<List<RentalPayment>> loadRentalFeePayments(String transactionId) {
    return _loadPayments(transactionId, paymentType: 'rental_fee');
  }

  Future<List<RentalPayment>> loadRentalExtensionPayments(
    String transactionId,
  ) {
    return _loadPayments(transactionId, paymentType: 'extension_fee');
  }

  Future<List<RentalPayment>> _loadPayments(
    String transactionId, {
    required String paymentType,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      '/rental-transactions/${Uri.encodeComponent(transactionId)}/payments',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _paymentFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawPayments = payload['data'];
    if (rawPayments is! List) {
      throw const AuthFailure('Data pembayaran dari server tidak valid.');
    }

    final payments = <RentalPayment>[];
    for (final rawPayment in rawPayments) {
      if (rawPayment is! Map<String, dynamic>) {
        throw const AuthFailure('Data pembayaran dari server tidak valid.');
      }
      if (rawPayment['payment_type'] != paymentType) continue;
      final payment = RentalPayment.fromApiJson(rawPayment);
      if (payment.transactionId != transactionId ||
          (paymentType == 'rental_fee' && payment.extensionId != null) ||
          (paymentType == 'extension_fee' && payment.extensionId == null)) {
        throw const AuthFailure('Data pembayaran dari server tidak valid.');
      }
      payments.add(payment);
    }
    return List.unmodifiable(payments);
  }

  Future<List<RentalExtensionDetails>> loadRentalExtensions(
    String transactionId,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      '/rental-transactions/${Uri.encodeComponent(transactionId)}/extensions',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _paymentFailure(response);
    }

    final rawExtensions = _decodeObject(response.body)['data'];
    if (rawExtensions is! List) {
      throw const AuthFailure('Data extension dari server tidak valid.');
    }

    final extensions = <RentalExtensionDetails>[];
    for (final rawExtension in rawExtensions) {
      if (rawExtension is! Map<String, dynamic>) {
        throw const AuthFailure('Data extension dari server tidak valid.');
      }
      final extension = RentalExtensionDetails.fromApiJson(rawExtension);
      if (extension.transactionId != transactionId) {
        throw const AuthFailure('Data extension dari server tidak valid.');
      }
      extensions.add(extension);
    }
    return List.unmodifiable(extensions);
  }

  Future<RentalExtensionDetails> submitRentalExtension({
    required String transactionId,
    required DateTime proposedDueAt,
  }) {
    return _sendRentalExtensionAction(
      transactionId: transactionId,
      action: null,
      method: 'POST',
      body: {'proposed_due_at': proposedDueAt.toUtc().toIso8601String()},
      expectedStatus: 201,
    );
  }

  Future<RentalExtensionDetails> acceptRentalExtension({
    required String transactionId,
    required String extensionId,
  }) {
    return _sendRentalExtensionAction(
      transactionId: transactionId,
      extensionId: extensionId,
      action: 'accept',
      method: 'PATCH',
      expectedStatus: 200,
    );
  }

  Future<RentalExtensionDetails> rejectRentalExtension({
    required String transactionId,
    required String extensionId,
  }) {
    return _sendRentalExtensionAction(
      transactionId: transactionId,
      extensionId: extensionId,
      action: 'reject',
      method: 'PATCH',
      expectedStatus: 200,
    );
  }

  Future<RentalExtensionDetails> withdrawRentalExtension({
    required String transactionId,
    required String extensionId,
  }) {
    return _sendRentalExtensionAction(
      transactionId: transactionId,
      extensionId: extensionId,
      action: 'withdraw',
      method: 'PATCH',
      expectedStatus: 200,
    );
  }

  Future<RentalExtensionDetails> _sendRentalExtensionAction({
    required String transactionId,
    required String? action,
    required String method,
    required int expectedStatus,
    String? extensionId,
    Map<String, String>? body,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final path = StringBuffer(
      '/rental-transactions/${Uri.encodeComponent(transactionId)}/extensions',
    );
    if (extensionId != null) {
      path.write('/${Uri.encodeComponent(extensionId)}');
    }
    if (action != null) {
      path.write('/$action');
    }
    final response = await _send(
      method,
      path.toString(),
      token: token,
      body: body,
    );
    if (response.statusCode != expectedStatus) {
      throw _paymentFailure(response);
    }

    final rawExtension = _decodeObject(response.body)['data'];
    if (rawExtension is! Map<String, dynamic>) {
      throw const AuthFailure('Data extension dari server tidak valid.');
    }
    final extension = RentalExtensionDetails.fromApiJson(rawExtension);
    if (extension.transactionId != transactionId ||
        (extensionId != null && extension.id != extensionId)) {
      throw const AuthFailure('Data extension dari server tidak valid.');
    }
    return extension;
  }

  Future<RentalPayment> reportRentalFeePayment({
    required String transactionId,
    required String paymentMethod,
    String? paymentNote,
    PaymentProofFile? proof,
  }) async {
    return _reportPayment(
      transactionId: transactionId,
      paymentMethod: paymentMethod,
      paymentNote: paymentNote,
      proof: proof,
      path:
          '/rental-transactions/${Uri.encodeComponent(transactionId)}/payments',
      expectedPaymentType: 'rental_fee',
    );
  }

  Future<RentalPayment> reportRentalExtensionPayment({
    required String transactionId,
    required String extensionId,
    required String paymentMethod,
    String? paymentNote,
    PaymentProofFile? proof,
  }) {
    return _reportPayment(
      transactionId: transactionId,
      paymentMethod: paymentMethod,
      paymentNote: paymentNote,
      proof: proof,
      path:
          '/rental-transactions/${Uri.encodeComponent(transactionId)}'
          '/extensions/${Uri.encodeComponent(extensionId)}/payments',
      expectedPaymentType: 'extension_fee',
      expectedExtensionId: extensionId,
    );
  }

  Future<RentalPayment> _reportPayment({
    required String transactionId,
    required String paymentMethod,
    required String path,
    required String expectedPaymentType,
    String? expectedExtensionId,
    String? paymentNote,
    PaymentProofFile? proof,
  }) async {
    if (!const {
      'cash',
      'bank_transfer',
      'other_manual',
    }.contains(paymentMethod)) {
      throw const AuthFailure('Metode pembayaran tidak valid.');
    }
    if (paymentMethod != 'cash' && proof == null) {
      throw const AuthFailure('Pilih bukti pembayaran terlebih dahulu.');
    }
    if (proof != null) {
      final extension = proof.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'pdf'}.contains(extension)) {
        throw const AuthFailure('Format bukti harus JPG, JPEG, PNG, atau PDF.');
      }
      if (proof.bytes.length > 5 * 1024 * 1024) {
        throw const AuthFailure('Ukuran bukti maksimal 5 MB.');
      }
    }

    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl$path'))
      ..followRedirects = false
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields['payment_method'] = paymentMethod;
    final note = paymentNote?.trim();
    if (note != null && note.isNotEmpty) {
      request.fields['payment_note'] = note;
    }
    if (proof != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'proof',
          proof.bytes,
          filename: proof.name,
        ),
      );
    }

    final response = await _sendMultipart(request);
    return _parsePaymentActionResponse(
      response,
      expectedStatus: 201,
      transactionId: transactionId,
      expectedPaymentType: expectedPaymentType,
      expectedExtensionId: expectedExtensionId,
    );
  }

  Future<RentalPayment> confirmRentalFeePayment({
    required String transactionId,
    required String paymentId,
  }) async {
    final response = await _sendPaymentAction(
      transactionId: transactionId,
      paymentId: paymentId,
      action: 'confirm',
    );
    return _parsePaymentActionResponse(
      response,
      expectedStatus: 200,
      transactionId: transactionId,
    );
  }

  Future<RentalPayment> rejectRentalFeePayment({
    required String transactionId,
    required String paymentId,
    String? rejectionNote,
  }) async {
    final note = rejectionNote?.trim();
    final response = await _sendPaymentAction(
      transactionId: transactionId,
      paymentId: paymentId,
      action: 'reject',
      body: note == null || note.isEmpty ? null : {'rejection_note': note},
    );
    return _parsePaymentActionResponse(
      response,
      expectedStatus: 200,
      transactionId: transactionId,
    );
  }

  Future<RentalPayment> confirmRentalExtensionPayment({
    required String transactionId,
    required String extensionId,
    required String paymentId,
  }) async {
    final response = await _sendPaymentAction(
      transactionId: transactionId,
      extensionId: extensionId,
      paymentId: paymentId,
      action: 'confirm',
    );
    return _parsePaymentActionResponse(
      response,
      expectedStatus: 200,
      transactionId: transactionId,
      expectedPaymentType: 'extension_fee',
      expectedExtensionId: extensionId,
    );
  }

  Future<RentalPayment> rejectRentalExtensionPayment({
    required String transactionId,
    required String extensionId,
    required String paymentId,
    String? rejectionNote,
  }) async {
    final note = rejectionNote?.trim();
    final response = await _sendPaymentAction(
      transactionId: transactionId,
      extensionId: extensionId,
      paymentId: paymentId,
      action: 'reject',
      body: note == null || note.isEmpty ? null : {'rejection_note': note},
    );
    return _parsePaymentActionResponse(
      response,
      expectedStatus: 200,
      transactionId: transactionId,
      expectedPaymentType: 'extension_fee',
      expectedExtensionId: extensionId,
    );
  }

  Future<RentalPaymentProof> loadRentalPaymentProof({
    required String transactionId,
    required RentalPayment payment,
  }) async {
    final proofUrl = payment.proofUrl;
    final proofUri = proofUrl == null ? null : Uri.tryParse(proofUrl);
    final apiUri = Uri.parse(_baseUrl);
    if (payment.transactionId != transactionId ||
        !payment.hasProof ||
        proofUri == null ||
        !proofUri.hasScheme ||
        proofUri.host.isEmpty ||
        proofUri.userInfo.isNotEmpty ||
        (proofUri.scheme != 'http' && proofUri.scheme != 'https') ||
        !_hasSameOrigin(proofUri, apiUri)) {
      throw const AuthFailure(
        'URL bukti pembayaran berada di origin yang tidak diizinkan.',
      );
    }

    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request = http.Request('GET', proofUri)
      ..followRedirects = false
      ..headers.addAll({
        'Accept': 'image/*, application/pdf',
        'Authorization': 'Bearer $token',
      });
    final response = await _sendStreamed(request);
    if (response.statusCode != 200) {
      throw _paymentFailure(response);
    }

    return RentalPaymentProof(
      bytes: response.bodyBytes,
      contentType: (response.headers['content-type'] ?? '')
          .split(';')
          .first
          .trim()
          .toLowerCase(),
    );
  }

  Future<http.Response> _sendPaymentAction({
    required String transactionId,
    required String paymentId,
    required String action,
    String? extensionId,
    Map<String, String>? body,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }
    final paymentPath = extensionId == null
        ? '/rental-transactions/${Uri.encodeComponent(transactionId)}'
              '/payments/${Uri.encodeComponent(paymentId)}/$action'
        : '/rental-transactions/${Uri.encodeComponent(transactionId)}'
              '/extensions/${Uri.encodeComponent(extensionId)}'
              '/payments/${Uri.encodeComponent(paymentId)}/$action';
    return _send('PATCH', paymentPath, token: token, body: body);
  }

  RentalPayment _parsePaymentActionResponse(
    http.Response response, {
    required int expectedStatus,
    required String transactionId,
    String expectedPaymentType = 'rental_fee',
    String? expectedExtensionId,
  }) {
    if (response.statusCode != expectedStatus) {
      throw _paymentFailure(response);
    }
    final rawPayment = _decodeObject(response.body)['data'];
    if (rawPayment is! Map<String, dynamic>) {
      throw const AuthFailure('Data pembayaran dari server tidak valid.');
    }
    final payment = RentalPayment.fromApiJson(rawPayment);
    if (payment.transactionId != transactionId ||
        payment.paymentType != expectedPaymentType ||
        payment.extensionId != expectedExtensionId) {
      throw const AuthFailure('Data pembayaran dari server tidak valid.');
    }
    return payment;
  }

  Future<http.Response> _sendMultipart(http.MultipartRequest request) async {
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthFailure('Koneksi ke server terlalu lama. Coba lagi.');
    } on http.ClientException {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa jaringan dan alamat API.',
      );
    }
  }

  Future<http.Response> _sendStreamed(http.Request request) async {
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthFailure('Koneksi ke server terlalu lama. Coba lagi.');
    } on http.ClientException {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa jaringan dan alamat API.',
      );
    }
  }

  Future<List<RentalTransactionDetails>> _loadRentalTransactions(
    String path,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('GET', path, token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawTransactions = payload['data'];
    if (rawTransactions is! List) {
      throw const AuthFailure('Data transaksi dari server tidak valid.');
    }

    final transactions = <RentalTransactionDetails>[];
    for (final rawTransaction in rawTransactions) {
      if (rawTransaction is! Map<String, dynamic>) {
        throw const AuthFailure('Data transaksi dari server tidak valid.');
      }
      transactions.add(RentalTransactionDetails.fromApiJson(rawTransaction));
    }
    return List.unmodifiable(transactions);
  }

  Future<RentalRequestDetails> loadRentalRequestDetails(
    String rentalRequestId,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      '/rental-requests/${Uri.encodeComponent(rentalRequestId)}',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _rentalRequestFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawRequest = payload['data'];
    if (rawRequest is! Map<String, dynamic>) {
      throw const AuthFailure('Data detail pengajuan dari server tidak valid.');
    }
    return RentalRequestDetails.fromApiJson(rawRequest);
  }

  Future<void> cancelRentalRequest(String rentalRequestId) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/rental-requests/${Uri.encodeComponent(rentalRequestId)}/cancel',
      token: token,
    );
    if (response.statusCode != 200) {
      throw _rentalRequestFailure(response);
    }
  }

  Future<List<ConversationMessage>> loadConversationMessages(
    String rentalRequestId,
  ) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      _conversationMessagesPath(rentalRequestId),
      token: token,
    );
    if (response.statusCode != 200) {
      throw _conversationFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawMessages = payload['data'];
    if (rawMessages is! List) {
      throw const AuthFailure('Data percakapan dari server tidak valid.');
    }
    return List.unmodifiable(
      rawMessages.map((rawMessage) {
        if (rawMessage is! Map<String, dynamic>) {
          throw const AuthFailure('Data pesan dari server tidak valid.');
        }
        return ConversationMessage.fromApiJson(rawMessage);
      }),
    );
  }

  Future<ConversationMessage> sendConversationMessage({
    required String rentalRequestId,
    required String content,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'POST',
      _conversationMessagesPath(rentalRequestId),
      token: token,
      body: {'content': content},
    );
    if (response.statusCode != 201) {
      throw _conversationFailure(response);
    }

    final payload = _decodeObject(response.body);
    final rawMessage = payload['data'];
    if (rawMessage is! Map<String, dynamic>) {
      throw const AuthFailure('Data pesan dari server tidak valid.');
    }
    return ConversationMessage.fromApiJson(rawMessage);
  }

  String _conversationMessagesPath(String rentalRequestId) =>
      '/rental-requests/${Uri.encodeComponent(rentalRequestId)}/conversation/messages';

  Future<void> acceptRentalNegotiation({
    required String rentalRequestId,
    required String negotiationId,
  }) {
    return _sendNegotiationAction(
      rentalRequestId: rentalRequestId,
      negotiationId: negotiationId,
      action: 'accept',
    );
  }

  Future<void> rejectRentalNegotiation({
    required String rentalRequestId,
    required String negotiationId,
  }) {
    return _sendNegotiationAction(
      rentalRequestId: rentalRequestId,
      negotiationId: negotiationId,
      action: 'reject',
    );
  }

  Future<void> counterRentalNegotiation({
    required String rentalRequestId,
    required String negotiationId,
    required String proposedDailyPrice,
    required DateTime proposedStartAt,
    required DateTime proposedDueAt,
    String? message,
  }) async {
    final payload = <String, String>{
      'proposed_daily_price': proposedDailyPrice,
      'proposed_start_at': proposedStartAt.toUtc().toIso8601String(),
      'proposed_due_at': proposedDueAt.toUtc().toIso8601String(),
      if (message != null && message.isNotEmpty) 'message': message,
    };
    await _sendNegotiationAction(
      rentalRequestId: rentalRequestId,
      negotiationId: negotiationId,
      action: 'counter',
      body: payload,
    );
  }

  Future<void> _sendNegotiationAction({
    required String rentalRequestId,
    required String negotiationId,
    required String action,
    Map<String, String>? body,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'PATCH',
      '/rental-requests/${Uri.encodeComponent(rentalRequestId)}'
          '/negotiations/${Uri.encodeComponent(negotiationId)}/$action',
      token: token,
      body: body,
    );
    if (response.statusCode != 200) {
      throw _rentalRequestFailure(response);
    }
  }

  Future<List<RentalRequestSummary>> _loadRentalRequests(String path) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send('GET', path, token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawRequests = payload['data'];
    if (rawRequests is! List) {
      throw const AuthFailure('Data pengajuan dari server tidak valid.');
    }

    final requests = <RentalRequestSummary>[];
    for (final rawRequest in rawRequests) {
      if (rawRequest is! Map<String, dynamic>) {
        throw const AuthFailure('Data pengajuan dari server tidak valid.');
      }
      requests.add(RentalRequestSummary.fromApiJson(rawRequest));
    }

    return List.unmodifiable(requests);
  }

  Future<CatalogItem> loadItemDetail(String itemId) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final response = await _send(
      'GET',
      '/items/${Uri.encodeComponent(itemId)}',
      token: token,
    );
    if (response.statusCode == 404) {
      throw const AuthFailure('Detail barang tidak dapat ditampilkan.');
    }
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final payload = _decodeObject(response.body);
    final rawItem = payload['data'];
    if (rawItem is! Map<String, dynamic>) {
      throw const AuthFailure('Data detail barang dari server tidak valid.');
    }

    return CatalogItem.fromApiJson(rawItem);
  }

  Future<void> submitRentalRequest({
    required String itemId,
    required String proposedDailyPrice,
    required DateTime proposedStartAt,
    required DateTime proposedDueAt,
    String? requestMessage,
  }) async {
    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final message = requestMessage?.trim();
    final response = await _send(
      'POST',
      '/items/${Uri.encodeComponent(itemId)}/rental-requests',
      token: token,
      body: {
        'proposed_daily_price': proposedDailyPrice,
        'proposed_start_at': proposedStartAt.toUtc().toIso8601String(),
        'proposed_due_at': proposedDueAt.toUtc().toIso8601String(),
        if (message != null && message.isNotEmpty) 'request_message': message,
      },
    );
    if (response.statusCode != 201) {
      throw _rentalRequestFailure(response);
    }
  }

  Future<Uint8List> loadItemImage(String imageUrl) async {
    final imageUri = _protectedImageUri(
      imageUrl,
      'URL gambar berada di origin yang tidak diizinkan.',
    );

    final token = _activeToken ?? await _tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const AuthFailure('Sesi tidak tersedia. Silakan masuk kembali.');
    }

    final request = http.Request('GET', imageUri)
      ..followRedirects = false
      ..headers.addAll({'Accept': 'image/*', 'Authorization': 'Bearer $token'});

    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const AuthFailure('Gambar barang tidak dapat dimuat.');
      }

      return response.bodyBytes;
    } on TimeoutException {
      throw const AuthFailure('Pemuatan gambar terlalu lama. Coba lagi.');
    } on http.ClientException {
      throw const AuthFailure('Gambar barang tidak dapat dimuat.');
    }
  }

  static bool _hasSameOrigin(Uri first, Uri second) {
    return first.scheme.toLowerCase() == second.scheme.toLowerCase() &&
        first.host.toLowerCase() == second.host.toLowerCase() &&
        _effectivePort(first) == _effectivePort(second);
  }

  Uri _protectedImageUri(String imageUrl, String failureMessage) {
    final imageUri = Uri.tryParse(imageUrl);
    final apiUri = Uri.parse(_baseUrl);
    if (imageUri == null ||
        !imageUri.hasScheme ||
        imageUri.host.isEmpty ||
        (imageUri.scheme != 'http' && imageUri.scheme != 'https') ||
        !_hasSameOrigin(imageUri, apiUri)) {
      throw AuthFailure(failureMessage);
    }

    return imageUri;
  }

  AuthFailure _profilePhotoFailure(http.Response response) {
    final payload = _tryDecodeObject(response.body);
    final message = payload?['message'];
    final responseMessage = message is String && message.trim().isNotEmpty
        ? message
        : null;

    return switch (response.statusCode) {
      403 => const AuthFailure('Akun tidak aktif atau tidak dapat digunakan.'),
      404 => const AuthFailure('Foto profil tidak ditemukan.'),
      422 => AuthFailure(
        _firstValidationError(payload) ??
            responseMessage ??
            'Pilih foto JPG, JPEG, atau PNG dengan ukuran maksimal 5 MB.',
      ),
      _ => _failureForStatus(response.statusCode),
    };
  }

  static int? _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return switch (uri.scheme.toLowerCase()) {
      'http' => 80,
      'https' => 443,
      _ => null,
    };
  }

  Future<void> logout() async {
    final token = _activeToken ?? await _tokenStore.read();
    try {
      if (token != null && token.isNotEmpty) {
        final response = await _send('POST', '/auth/logout', token: token);
        if (response.statusCode != 200 && response.statusCode != 401) {
          throw _failureForStatus(response.statusCode);
        }
      }
    } finally {
      _activeToken = null;
      await _tokenStore.delete();
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = Uri.parse('$_baseUrl$path');
    try {
      final request = switch (method) {
        'POST' => _client.post(
          uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'GET' => _client.get(uri, headers: headers),
        'PATCH' => _client.patch(
          uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError.value(method, 'method'),
      };
      return await request.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthFailure('Koneksi ke server terlalu lama. Coba lagi.');
    } on http.ClientException {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa jaringan dan alamat API.',
      );
    }
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      throw const AuthFailure('Respons server tidak valid. Coba lagi.');
    }
    throw const AuthFailure('Respons server tidak valid. Coba lagi.');
  }

  AuthFailure _failureForStatus(
    int statusCode, {
    bool loginRequest = false,
    bool registrationRequest = false,
  }) {
    return switch (statusCode) {
      401 => AuthFailure(
        loginRequest
            ? 'Email atau kata sandi salah.'
            : 'Sesi tidak valid. Silakan masuk kembali.',
      ),
      403 => const AuthFailure('Akun tidak aktif atau tidak dapat digunakan.'),
      422 => AuthFailure(
        registrationRequest
            ? 'Periksa kembali data pendaftaran.'
            : 'Periksa kembali format email dan kata sandi.',
      ),
      429 => const AuthFailure(
        'Terlalu banyak percobaan. Coba lagi sebentar lagi.',
      ),
      >= 500 => const AuthFailure('Server sedang bermasalah. Coba lagi nanti.'),
      _ => const AuthFailure('Permintaan tidak dapat diproses. Coba lagi.'),
    };
  }

  AuthFailure _rentalRequestFailure(http.Response response) {
    final payload = _tryDecodeObject(response.body);
    final message = payload?['message'];
    final responseMessage = message is String && message.trim().isNotEmpty
        ? message
        : null;

    return switch (response.statusCode) {
      401 => const AuthFailure('Sesi tidak valid. Silakan masuk kembali.'),
      403 => AuthFailure(responseMessage ?? 'Pengajuan tidak diizinkan.'),
      404 => const AuthFailure(
        'Pengajuan tidak dapat diproses. Silakan coba lagi.',
      ),
      409 => AuthFailure(
        responseMessage ?? 'Pengajuan bertentangan dengan permintaan yang ada.',
      ),
      422 => AuthFailure(
        _firstValidationError(payload) ??
            (responseMessage == 'The given data was invalid.'
                ? null
                : responseMessage) ??
            'Periksa kembali data pengajuan.',
      ),
      _ => _failureForStatus(response.statusCode),
    };
  }

  AuthFailure _paymentFailure(http.Response response) {
    final payload = _tryDecodeObject(response.body);
    final message = payload?['message'];
    final responseMessage = message is String && message.trim().isNotEmpty
        ? message
        : null;

    return switch (response.statusCode) {
      401 => const AuthFailure('Sesi tidak valid. Silakan masuk kembali.'),
      403 => AuthFailure(responseMessage ?? 'Aksi pembayaran tidak diizinkan.'),
      404 => const AuthFailure(
        'Informasi pembayaran tidak dapat ditampilkan. Coba lagi.',
      ),
      409 => AuthFailure(
        responseMessage ?? 'Status pembayaran telah berubah. Muat ulang data.',
      ),
      422 => AuthFailure(
        _firstValidationError(payload) ??
            (responseMessage == 'The given data was invalid.'
                ? null
                : responseMessage) ??
            'Periksa kembali data pembayaran.',
      ),
      _ => _failureForStatus(response.statusCode),
    };
  }

  AuthFailure _conversationFailure(http.Response response) {
    final payload = _tryDecodeObject(response.body);
    final message = payload?['message'];
    final responseMessage = message is String && message.trim().isNotEmpty
        ? message
        : null;

    return switch (response.statusCode) {
      401 => const AuthFailure('Sesi tidak valid. Silakan masuk kembali.'),
      403 => const AuthFailure('Anda tidak dapat mengakses percakapan ini.'),
      404 => const AuthFailure('Percakapan tidak ditemukan.'),
      409 => AuthFailure(responseMessage ?? 'Percakapan sudah ditutup.'),
      422 => AuthFailure(
        _firstValidationError(payload) ??
            responseMessage ??
            'Pesan tidak dapat dikirim. Periksa kembali isinya.',
      ),
      _ => _failureForStatus(response.statusCode),
    };
  }

  Map<String, dynamic>? _tryDecodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  String? _firstValidationError(Map<String, dynamic>? payload) {
    final errors = payload?['errors'];
    if (errors is! Map) return null;

    for (final error in errors.values) {
      if (error is String && error.trim().isNotEmpty) {
        return error;
      }
      if (error is List) {
        for (final message in error) {
          if (message is String && message.trim().isNotEmpty) {
            return message;
          }
        }
      }
    }

    return null;
  }

  void close() {
    _client.close();
  }
}
