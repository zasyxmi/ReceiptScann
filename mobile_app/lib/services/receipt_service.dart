import 'dart:async';

import '../models/expense_summary_model.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../exceptions/receipt_api_exception.dart';
import '../models/receipt_scan_result.dart';
import '../models/receipt_draft.dart';
import '../models/receipt_save_result.dart';
import '../models/receipt_model.dart';
import 'auth_service.dart';
import '../models/manual_receipt_draft.dart';
import 'receipt_image_service.dart';

typedef ReceiptTokenProvider = Future<String?> Function({bool forceRefresh});

class ReceiptScanException extends ReceiptApiException {
  const ReceiptScanException(
    super.message, {
    super.kind,
    super.statusCode,
    super.retryAfterSeconds,
  });
}

class ReceiptSaveException extends ReceiptApiException {
  const ReceiptSaveException(
    super.message, {
    super.outcomeUnknown,
    super.kind,
    super.statusCode,
    super.retryAfterSeconds,
  });
}

class ReceiptService {
  ReceiptService({
    ReceiptTokenProvider? tokenProvider,
    http.Client Function()? clientFactory,
    String? Function()? userIdProvider,
    Stream<String?> Function()? sessionChanges,
    this.timeout = const Duration(seconds: 60),
  }) : _tokenProvider = tokenProvider ?? _currentToken,
       _clientFactory = clientFactory ?? http.Client.new,
       _userIdProvider = userIdProvider ?? _currentUserId,
       _sessionChanges =
           sessionChanges ??
           (userIdProvider == null
               ? _currentSessionChanges
               : _emptySessionChanges);

  static String? _currentUserId() => AuthService().currentUser?.uid;
  static Stream<String?> _currentSessionChanges() =>
      AuthService().authStateChanges.map((user) => user?.uid);
  static Stream<String?> _emptySessionChanges() => const Stream.empty();

  static Future<String?> _currentToken({bool forceRefresh = false}) =>
      AuthService().getIdToken(forceRefresh: forceRefresh);

  final ReceiptTokenProvider _tokenProvider;
  final http.Client Function() _clientFactory;
  final Duration timeout;
  final String? Function() _userIdProvider;
  final Stream<String?> Function() _sessionChanges;
  http.Client? _activeClient;
  Completer<void>? _activeCancellation;
  bool _disposed = false;
  String? _boundOwner;
  bool _sessionInvalid = false;
  bool _saveOutcomeUnknown = false;
  bool _saveConfirmed = false;
  bool get hasUnconfirmedSave => _saveOutcomeUnknown;
  String? get currentUserId => _userIdProvider();
  Stream<String?> get userChanges => _sessionChanges();

  /// Read only the backend's authenticated-user collection. Optional query
  /// fields prepare future filtering without exposing a client userId argument.
  Future<List<ReceiptModel>> getReceipts({
    String? search,
    String? category,
    String? month,
    String sort = 'latest',
  }) async {
    if ((search?.trim().length ?? 0) > 150 ||
        (category != null &&
            category.isNotEmpty &&
            !receiptCategories.contains(category)) ||
        (month != null &&
            month.isNotEmpty &&
            !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) ||
        !['latest', 'oldest'].contains(sort)) {
      throw const ReceiptApiException(
        'Invalid receipt search or filter options.',
        kind: ReceiptErrorKind.invalidRequest,
      );
    }
    final uri = Uri.parse(ApiConfig.receipts).replace(
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (category != null && category.isNotEmpty) 'category': category,
        if (month != null && month.isNotEmpty) 'month': month,
        'sort': sort,
      },
    );
    return _getAuthenticatedData<List<ReceiptModel>>(uri, (json, owner) {
      if (json['success'] != true ||
          json['receipts'] is! List ||
          json['totalReceipts'] is! int ||
          json['totalReceipts'] != (json['receipts'] as List).length) {
        throw const FormatException('Invalid receipt list');
      }
      final receipts = <ReceiptModel>[];
      for (final item in json['receipts'] as List) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid receipt entry');
        }
        final receipt = ReceiptModel.fromJson(item);
        if (receipt.userId != owner) {
          throw const ReceiptApiException(
            'The receipt response does not belong to your account. Please sign in again.',
            kind: ReceiptErrorKind.authorization,
          );
        }
        receipts.add(receipt);
      }
      return List<ReceiptModel>.unmodifiable(receipts);
    });
  }

  Future<ExpenseSummary> getExpenseSummary({String? month}) async {
    if (month != null &&
        !RegExp(r'^(20\d{2}|2100)-(0[1-9]|1[0-2])$').hasMatch(month)) {
      throw const ReceiptApiException(
        'Choose a valid month between 2000 and 2100.',
        kind: ReceiptErrorKind.invalidRequest,
      );
    }
    final uri = Uri.parse(ApiConfig.expenseSummary)
        .replace(queryParameters: month == null ? null : {'month': month});
    return _getAuthenticatedData<ExpenseSummary>(uri, (json, owner) {
      if (json['success'] != true || json['data'] is! Map<String, dynamic>) {
        throw const FormatException();
      }
      final result = ExpenseSummary.fromJson(json['data']);
      if (month != null && result.month != month) throw const FormatException();
      return result;
    });
  }

  Future<T> _getAuthenticatedData<T>(
    Uri uri,
    T Function(Map<String, dynamic>, String) parse,
  ) async {
    if (_disposed || _activeClient != null) {
      throw const ReceiptApiException(
        'Another request is in progress or this screen has closed.',
      );
    }
    final owner = _userIdProvider();
    if (owner == null ||
        owner.isEmpty ||
        _sessionInvalid ||
        (_boundOwner != null && _boundOwner != owner)) {
      throw const ReceiptApiException(
        'Please sign in again to view your receipts.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    _boundOwner = owner;
    final client = _clientFactory();
    final cancelled = Completer<void>();
    _activeClient = client;
    _activeCancellation = cancelled;
    StreamSubscription<String?>? subscription;
    Future<T> load() async {
      var token = await _tokenProvider(forceRefresh: false);
      _checkActive(client);
      if (token == null || token.isEmpty) {
        throw const ReceiptApiException(
          'Please sign in again to view your receipts.',
          kind: ReceiptErrorKind.authentication,
        );
      }
      Future<http.Response> send(String authToken) async {
        _checkActive(client);
        final request = http.Request('GET', uri)
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $authToken'
          ..headers['Accept'] = 'application/json';
        return http.Response.fromStream(await client.send(request));
      }

      var response = await send(token);
      _checkActive(client);
      if (response.statusCode == 401) {
        token = await _tokenProvider(forceRefresh: true);
        _checkActive(client);
        if (token == null || token.isEmpty) {
          throw const ReceiptApiException(
            'Your session has expired. Please sign in again.',
            kind: ReceiptErrorKind.authentication,
          );
        }
        response = await send(token);
        _checkActive(client);
      }
      if (response.statusCode != 200) {
        if (response.statusCode == 400) {
          throw const ReceiptApiException(
            'Unable to load receipts with these options. Please try again.',
            kind: ReceiptErrorKind.invalidRequest,
            statusCode: 400,
          );
        }
        throw ReceiptApiException.fromResponse(response);
      }
      final json = jsonDecode(response.body);
      if (json is! Map<String, dynamic>) throw const FormatException();
      return parse(json, owner);
    }

    try {
      subscription = _sessionChanges().listen(
        (uid) {
          if (uid != owner) {
            _sessionInvalid = true;
            client.close();
            if (!cancelled.isCompleted) cancelled.complete();
          }
        },
        onError: (Object error) {
          _sessionInvalid = true;
          client.close();
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      return await Future.any<T>([
        load(),
        cancelled.future.then<T>((_) {
          _checkActive(client);
          throw const ReceiptApiException('Receipt loading was cancelled.');
        }),
      ]).timeout(timeout);
    } on ReceiptApiException {
      rethrow;
    } on TimeoutException {
      throw const ReceiptApiException(
        'Loading receipts timed out. Check your connection and try again.',
        kind: ReceiptErrorKind.timeout,
      );
    } on FirebaseAuthException {
      throw const ReceiptApiException(
        'Unable to authenticate. Check your connection or sign in again.',
        kind: ReceiptErrorKind.authentication,
      );
    } on FormatException {
      throw const ReceiptApiException(
        'The server returned invalid financial data. Please refresh or try again later.',
        kind: ReceiptErrorKind.unexpectedResponse,
      );
    } catch (_) {
      throw const ReceiptApiException(
        'Unable to load receipts. Check your connection and that the backend is running.',
        kind: ReceiptErrorKind.network,
      );
    } finally {
      await subscription?.cancel();
      client.close();
      if (identical(_activeClient, client)) _activeClient = null;
      if (identical(_activeCancellation, cancelled)) _activeCancellation = null;
    }
  }

  Future<ReceiptModel> getReceiptById(String id) async {
    final response = await _readPrivate(id, image: false);
    try {
      final json = jsonDecode(utf8.decode(response));
      if (json is! Map<String, dynamic> ||
          json['success'] != true ||
          json['receipt'] is! Map<String, dynamic>) {
        throw const FormatException();
      }
      final receipt = ReceiptModel.fromJson(json['receipt']);
      if (receipt.id != id || receipt.userId != currentUserId) {
        throw const FormatException();
      }
      return receipt;
    } catch (_) {
      throw const ReceiptApiException('Invalid receipt details response.');
    }
  }

  Future<Uint8List> getReceiptImage(String id) => _readPrivate(id, image: true);

  Future<void> updateReceipt(String id, ManualReceiptDraft draft) async {
    if (draft.ownerUserId != currentUserId) {
      throw const ReceiptApiException(
        'Session changed. Reopen the receipt.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    await _mutateReceipt(id, 'PUT', body: draft.toJson());
  }

  Future<void> deleteReceipt(String id, {required String ownerUserId}) async {
    if (ownerUserId != currentUserId) {
      throw const ReceiptApiException(
        'Session changed. Reopen the receipt.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    await _mutateReceipt(id, 'DELETE');
  }

  Future<void> _mutateReceipt(
    String id,
    String method, {
    Map<String, Object>? body,
  }) async {
    final bytes = await _readPrivate(
      id,
      image: false,
      method: method,
      body: body,
    );
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic> ||
          json['success'] != true ||
          json['receiptId'] != id ||
          (method == 'DELETE' && json['imageDeleted'] is! bool)) {
        throw const FormatException();
      }
    } catch (_) {
      throw const ReceiptApiException(
        'The operation outcome could not be confirmed. Refresh receipt history before trying again.',
        outcomeUnknown: true,
      );
    }
  }

  Future<Uint8List> _readPrivate(
    String id, {
    required bool image,
    String method = 'GET',
    Map<String, Object>? body,
  }) async {
    if (id.isEmpty || id.contains('/') || id == '.' || id == '..') {
      throw const ReceiptApiException('Invalid receipt identifier.');
    }
    final mutating = method != 'GET';
    var submitted = false;
    final owner = currentUserId;
    if (owner == null ||
        _disposed ||
        _sessionInvalid ||
        (_boundOwner != null && _boundOwner != owner)) {
      throw const ReceiptApiException(
        'Please sign in again.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    if (_activeClient != null) {
      throw const ReceiptApiException('Another request is in progress.');
    }
    _boundOwner = owner;
    final client = _clientFactory();
    _activeClient = client;
    final cancel = Completer<void>();
    _activeCancellation = cancel;
    StreamSubscription<String?>? subscription;
    Future<Uint8List> read() async {
      for (var attempt = 0; attempt < 2; attempt++) {
        final token = await _tokenProvider(forceRefresh: attempt == 1);
        _checkActive(client);
        if (token == null || token.isEmpty) {
          throw const ReceiptApiException(
            'Please sign in again.',
            kind: ReceiptErrorKind.authentication,
          );
        }
        final uri = Uri.parse(ApiConfig.receipts).replace(
          pathSegments: [
            ...Uri.parse(ApiConfig.receipts).pathSegments,
            id,
            if (image) 'image',
          ],
        );
        final request = http.Request(method, uri)
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = image
              ? 'image/jpeg,image/png,image/webp'
              : 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        submitted = mutating;
        final response = await client.send(request);
        _checkActive(client);
        if (response.statusCode == 401 && attempt == 0) {
          submitted = false;
          await response.stream.drain<void>();
          continue;
        }
        if (response.statusCode == 404) {
          submitted = false;
          throw ReceiptApiException(
            image ? 'Original image is unavailable.' : 'Receipt not found.',
          );
        }
        if (response.statusCode != 200) {
          if (mutating &&
              ![400, 401, 403, 404, 429].contains(response.statusCode)) {
            throw const ReceiptApiException(
              'The operation outcome could not be confirmed. Refresh receipt history before trying again.',
              outcomeUnknown: true,
            );
          }
          submitted = false;
          throw ReceiptApiException.fromResponse(
            http.Response('', response.statusCode, headers: response.headers),
            saving: mutating,
          );
        }
        final type = response.headers['content-type']
            ?.split(';')
            .first
            .trim()
            .toLowerCase();
        if (image &&
            !['image/jpeg', 'image/png', 'image/webp'].contains(type)) {
          throw const ReceiptApiException('Unsupported receipt image format.');
        }
        const limit = 5 * 1024 * 1024;
        if ((response.contentLength ?? 0) > limit) {
          throw const ReceiptApiException('Receipt response exceeds 5 MB.');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          _checkActive(client);
          if (bytes.length + chunk.length > limit) {
            throw const ReceiptApiException('Receipt response exceeds 5 MB.');
          }
          bytes.add(chunk);
        }
        final result = bytes.takeBytes();
        if (image) {
          try {
            final validated = await ReceiptImageService().validate(
              XFile.fromData(result),
            );
            if (validated.mimeType != type) {
              throw const ReceiptImageException('Image format does not match.');
            }
          } on ReceiptImageException {
            throw const ReceiptApiException(
              'The original receipt image is invalid or unreadable.',
            );
          }
        }
        _checkActive(client);
        return result;
      }
      throw const ReceiptApiException('Please sign in again.');
    }

    try {
      subscription = userChanges.listen(
        (uid) {
          if (uid != owner) {
            _sessionInvalid = true;
            client.close();
            if (!cancel.isCompleted) cancel.complete();
          }
        },
        onError: (Object error) {
          _sessionInvalid = true;
          client.close();
          if (!cancel.isCompleted) cancel.complete();
        },
      );
      return await Future.any<Uint8List>([
        read(),
        cancel.future.then<Uint8List>((_) {
          throw const ReceiptApiException(
            'Session changed. Please sign in again.',
            kind: ReceiptErrorKind.authentication,
          );
        }),
      ]).timeout(timeout);
    } on ReceiptApiException catch (error) {
      if (submitted &&
          !error.outcomeUnknown &&
          ![400, 401, 403, 404, 429].contains(error.statusCode)) {
        throw ReceiptApiException(
          'The operation outcome could not be confirmed. Refresh receipt history before trying again.',
          outcomeUnknown: true,
          kind: error.kind,
        );
      }
      rethrow;
    } on TimeoutException {
      if (submitted) {
        throw const ReceiptApiException(
          'The operation outcome could not be confirmed. Refresh receipt history before trying again.',
          outcomeUnknown: true,
        );
      }
      throw const ReceiptApiException(
        'Request timed out. Please retry.',
        kind: ReceiptErrorKind.timeout,
      );
    } catch (_) {
      if (submitted) {
        throw const ReceiptApiException(
          'The operation outcome could not be confirmed. Refresh receipt history before trying again.',
          outcomeUnknown: true,
        );
      }
      throw const ReceiptApiException(
        'Unable to load receipt. Check your connection and try again.',
      );
    } finally {
      await subscription?.cancel();
      client.close();
      if (identical(_activeClient, client)) _activeClient = null;
      if (identical(_activeCancellation, cancel)) _activeCancellation = null;
    }
  }

  static const _unknownSave = ReceiptApiException.unconfirmedSaveMessage;

  Future<ReceiptSaveResult> saveScannedReceipt(ReceiptDraft draft) =>
      _saveReceipt(draft: draft);
  Future<ReceiptSaveResult> createManualReceipt(ManualReceiptDraft draft) =>
      _saveReceipt(manual: draft);
  Future<ReceiptSaveResult> _saveReceipt({
    ReceiptDraft? draft,
    ManualReceiptDraft? manual,
  }) async {
    if (_disposed || _activeClient != null) {
      throw const ReceiptSaveException(
        'Another request is in progress or this screen has closed.',
      );
    }
    if (_saveOutcomeUnknown || _saveConfirmed) {
      throw ReceiptSaveException(
        _saveOutcomeUnknown
            ? _unknownSave
            : 'This receipt has already been saved.',
        outcomeUnknown: _saveOutcomeUnknown,
        kind: ReceiptErrorKind.unconfirmedSave,
      );
    }
    final owner = _userIdProvider();
    if (_sessionInvalid ||
        ((manual?.ownerUserId ?? draft?.ownerUserId) != null &&
            (manual?.ownerUserId ?? draft?.ownerUserId) != owner) ||
        (_boundOwner != null && _boundOwner != owner)) {
      throw const ReceiptSaveException(
        'This draft belongs to a different sign-in session. Return to the Dashboard and start a new scan.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    if (owner == null || owner.isEmpty) {
      throw const ReceiptSaveException(
        'Please sign in before saving a receipt.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    _boundOwner = owner;
    final client = _clientFactory();
    _activeClient = client;
    final cancelled = Completer<void>();
    _activeCancellation = cancelled;
    var submitted = false;
    var sessionChanged = false;
    StreamSubscription<String?>? subscription;
    void checkSession() {
      if (sessionChanged || _sessionInvalid || _userIdProvider() != owner) {
        throw ReceiptSaveException(
          'Your sign-in session changed. ${submitted ? _unknownSave : 'No receipt was submitted. Please sign in again.'}',
          outcomeUnknown: submitted,
          kind: ReceiptErrorKind.authentication,
        );
      }
      if (_disposed || !identical(_activeClient, client)) {
        throw ReceiptSaveException(
          submitted ? _unknownSave : 'Saving was cancelled.',
          outcomeUnknown: submitted,
        );
      }
    }

    Future<ReceiptSaveResult> save() async {
      // Re-read and validate the original local file before uploading. A missing
      // or changed file must not silently upload a different receipt.
      ReceiptImage? image;
      if (draft != null) {
        image = await ReceiptImageService().validate(draft.image.file);
        checkSession();
        if (image.mimeType != draft.image.mimeType ||
            !listEquals(image.bytes, draft.image.bytes)) {
          throw const ReceiptSaveException(
            'The original receipt image changed.',
          );
        }
      }
      Future<http.Response> send(String token) async {
        if (manual == null) {
          return _send(
            client,
            image!,
            token,
            endpoint: ApiConfig.receiptScanned,
            fields: draft!.toMultipartFields(),
          );
        }
        final request = http.Request('POST', Uri.parse(ApiConfig.receipts))
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode(manual.toJson());
        return http.Response.fromStream(await client.send(request));
      }

      var token = await _tokenProvider(forceRefresh: false);
      checkSession();
      if (token == null || token.isEmpty) {
        throw const ReceiptSaveException(
          'Your session has expired. Please sign in again.',
          kind: ReceiptErrorKind.authentication,
        );
      }
      submitted = true;
      var response = await send(token);
      checkSession();
      // Only an explicit auth rejection is safe to resend: middleware runs
      // before storage or Firestore writes. Never retry ambiguous creation.
      if (response.statusCode == 401) {
        submitted = false;
        token = await _tokenProvider(forceRefresh: true);
        checkSession();
        if (token == null || token.isEmpty) {
          throw const ReceiptSaveException(
            'Your session has expired. Please sign in again.',
            kind: ReceiptErrorKind.authentication,
          );
        }
        submitted = true;
        response = await send(token);
        checkSession();
      }
      if (response.statusCode != 201) {
        if (response.statusCode >= 500 ||
            ![
              400,
              401,
              403,
              404,
              413,
              415,
              422,
              429,
            ].contains(response.statusCode)) {
          throw const ReceiptSaveException(
            _unknownSave,
            outcomeUnknown: true,
            kind: ReceiptErrorKind.unconfirmedSave,
          );
        }
        final error = ReceiptApiException.fromResponse(response, saving: true);
        throw ReceiptSaveException(
          error.message,
          kind: error.kind,
          statusCode: error.statusCode,
          retryAfterSeconds: error.retryAfterSeconds,
        );
      }
      final json = jsonDecode(response.body);
      if (json is! Map<String, dynamic>) {
        throw const FormatException('Invalid save response');
      }
      if (manual != null) {
        final id = json['receiptId'];
        if (json['success'] != true ||
            id is! String ||
            id.trim().isEmpty ||
            id.contains('/') ||
            id == '.' ||
            id == '..') {
          throw const FormatException('Invalid manual save response');
        }
        return ReceiptSaveResult(receiptId: id);
      }
      return ReceiptSaveResult.fromJson(json, userId: owner);
    }

    try {
      subscription = _sessionChanges().listen(
        (uid) {
          if (uid != owner) {
            sessionChanged = true;
            _sessionInvalid = true;
            client.close();
            if (!cancelled.isCompleted) cancelled.complete();
          }
        },
        onError: (Object error) {
          sessionChanged = true;
          _sessionInvalid = true;
          client.close();
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      final result = await Future.any<ReceiptSaveResult>([
        save(),
        cancelled.future.then<ReceiptSaveResult>((_) {
          checkSession();
          throw ReceiptSaveException(
            submitted ? _unknownSave : 'Saving was cancelled.',
            outcomeUnknown: submitted,
          );
        }),
      ]).timeout(timeout);
      checkSession();
      _saveConfirmed = true;
      return result;
    } on ReceiptSaveException catch (error) {
      if (error.outcomeUnknown) _saveOutcomeUnknown = true;
      rethrow;
    } on ReceiptImageException catch (error) {
      throw ReceiptSaveException(
        error.message,
        kind: ReceiptErrorKind.imageValidation,
      );
    } catch (_) {
      _saveOutcomeUnknown = submitted;
      throw ReceiptSaveException(
        submitted ? _unknownSave : 'Unable to prepare the save request. Check your connection, image and sign-in session.',
        outcomeUnknown: submitted,
        kind: submitted
            ? ReceiptErrorKind.unconfirmedSave
            : ReceiptErrorKind.network,
      );
    } finally {
      await subscription?.cancel();
      client.close();
      if (identical(_activeClient, client)) _activeClient = null;
      if (identical(_activeCancellation, cancelled)) _activeCancellation = null;
    }
  }

  Future<ReceiptScanResult> scanReceipt(ReceiptImage image) async {
    if (_disposed || _activeClient != null) {
      throw const ReceiptScanException(
        'A scan is already in progress or this screen has closed.',
      );
    }
    if (image.bytes.isEmpty ||
        image.bytes.length > ReceiptImageService.maxImageBytes ||
        !['image/jpeg', 'image/png', 'image/webp'].contains(image.mimeType)) {
      throw const ReceiptScanException(
        'Please choose a valid JPEG, PNG or WebP image up to 5 MB.',
        kind: ReceiptErrorKind.imageValidation,
      );
    }
    final owner = _userIdProvider();
    if (owner == null ||
        owner.isEmpty ||
        _sessionInvalid ||
        (_boundOwner != null && _boundOwner != owner)) {
      throw const ReceiptScanException(
        'Please sign in with the original account before scanning.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    _boundOwner = owner;
    final client = _clientFactory();
    _activeClient = client;
    final cancelled = Completer<void>();
    _activeCancellation = cancelled;
    StreamSubscription<String?>? subscription;
    try {
      subscription = _sessionChanges().listen(
        (uid) {
          if (uid != owner) {
            _sessionInvalid = true;
            client.close();
            if (!cancelled.isCompleted) cancelled.complete();
          }
        },
        onError: (Object error) {
          _sessionInvalid = true;
          client.close();
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      return await Future.any<ReceiptScanResult>([
        _scan(client, image),
        cancelled.future.then<ReceiptScanResult>((_) {
          _checkActive(client);
          throw const ReceiptScanException('Scanning was cancelled.');
        }),
      ]).timeout(timeout);
    } on ReceiptScanException {
      rethrow;
    } on TimeoutException {
      throw const ReceiptScanException(
        'Scanning timed out. The server may still be processing the receipt. No retry was sent; retry manually only when ready.',
        kind: ReceiptErrorKind.timeout,
      );
    } on FirebaseAuthException {
      throw const ReceiptScanException(
        'Unable to authenticate. Check your connection or sign in again.',
        kind: ReceiptErrorKind.authentication,
      );
    } on FormatException {
      throw const ReceiptScanException(
        'The server returned an invalid scan response. Please try again later.',
      );
    } catch (_) {
      if (_sessionInvalid || _userIdProvider() != owner) {
        throw const ReceiptScanException(
          'Your sign-in session changed. Return to the Dashboard and start a new scan.',
          kind: ReceiptErrorKind.authentication,
        );
      }
      throw const ReceiptScanException(
        'Unable to connect to ReceiptScann. Check your connection and that the backend is running. No automatic retry was sent.',
        kind: ReceiptErrorKind.network,
      );
    } finally {
      await subscription?.cancel();
      client.close();
      if (identical(_activeClient, client)) _activeClient = null;
      if (identical(_activeCancellation, cancelled)) _activeCancellation = null;
    }
  }

  void _checkActive(http.Client client) {
    if (_sessionInvalid ||
        (_boundOwner != null && _userIdProvider() != _boundOwner)) {
      throw const ReceiptScanException(
        'Your sign-in session changed. Return to the Dashboard and start a new scan.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    if (_disposed || !identical(_activeClient, client)) {
      throw const ReceiptScanException('Scanning was cancelled.');
    }
  }

  Future<ReceiptScanResult> _scan(
    http.Client client,
    ReceiptImage image,
  ) async {
    var token = await _tokenProvider(forceRefresh: false);
    _checkActive(client);
    if (token == null || token.isEmpty) {
      throw const ReceiptScanException(
        'Please sign in before scanning a receipt.',
        kind: ReceiptErrorKind.authentication,
      );
    }
    var response = await _send(client, image, token);
    // The backend rejects 401 in verifyToken, before invoking paid OCR.
    // Refresh once only for that explicit rejection, never after network failure.
    if (response.statusCode == 401) {
      _checkActive(client);
      token = await _tokenProvider(forceRefresh: true);
      _checkActive(client);
      if (token == null || token.isEmpty) {
        throw const ReceiptScanException(
          'Your session has expired. Please sign in again.',
          kind: ReceiptErrorKind.authentication,
        );
      }
      response = await _send(client, image, token);
    }
    _checkActive(client);
    if (response.statusCode != 200) {
      final error = ReceiptApiException.fromResponse(response);
      throw ReceiptScanException(
        error.message,
        kind: error.kind,
        statusCode: error.statusCode,
        retryAfterSeconds: error.retryAfterSeconds,
      );
    }
    final json = jsonDecode(response.body);
    if (json is! Map<String, dynamic> ||
        json['success'] != true ||
        json['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid response envelope');
    }
    return ReceiptScanResult.fromJson(
      json['data'] as Map<String, dynamic>,
      ownerUserId: _boundOwner,
    );
  }

  Future<http.Response> _send(
    http.Client client,
    ReceiptImage image,
    String token, {
    String? endpoint,
    Map<String, String> fields = const {},
  }) async {
    _checkActive(client);
    final extension = image.mimeType == 'image/jpeg'
        ? 'jpg'
        : image.mimeType.split('/').last;
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse(endpoint ?? ApiConfig.receiptScan),
          )
          ..followRedirects = false
          ..fields.addAll(fields)
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json'
          ..files.add(
            http.MultipartFile.fromBytes(
              'image',
              image.bytes,
              filename: 'receipt.$extension',
              contentType: MediaType.parse(image.mimeType),
            ),
          );
    // MultipartRequest supplies its own Content-Type and boundary.
    return http.Response.fromStream(await client.send(request));
  }

  void dispose() {
    _disposed = true;
    if (_activeCancellation?.isCompleted == false) {
      _activeCancellation!.complete();
    }
    _activeClient?.close();
    _activeClient = null;
  }
}
