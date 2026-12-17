import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../models/complaint.dart';
import '../models/json_utils.dart';

class ComplaintService {
  ComplaintService(this._api);
  final ApiClient _api;

  /// A few current feedback items from other people (anonymised: no names, no places), for the
  /// welcome page — `GET /complaint/public/feed`, open to guests.
  Future<List<({String content, String status, List<String> offices})>>
      publicFeed({int limit = 6}) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/complaint/public/feed',
      query: {'limit': limit},
    );
    return asMapList(res.data?['data'])
        .map(
          (m) => (
            content: asString(m['content']),
            status: asString(m['status']),
            offices: (m['offices'] is List)
                ? (m['offices'] as List).map((e) => e.toString()).toList()
                : <String>[],
          ),
        )
        .where((i) => i.content.isNotEmpty)
        .toList();
  }

  Future<List<MultipartFile>> _files(List<XFile> photos) async {
    final out = <MultipartFile>[];
    for (final p in photos) {
      out.add(
        await MultipartFile.fromFile(
          p.path,
          filename: p.name,
          contentType: MediaType('image', _ext(p.name)),
        ),
      );
    }
    return out;
  }

  String _ext(String name) {
    final i = name.lastIndexOf('.');
    final e = i == -1 ? 'jpeg' : name.substring(i + 1).toLowerCase();
    return e == 'jpg' ? 'jpeg' : e;
  }

  /// Filing with an account — `POST /complaint/account` (multipart). Returns the new reference
  /// number and where it stands (`ongoing` once routed to an office, `unassigned` otherwise).
  Future<({String referenceNo, String status})> fileAccountComplaint({
    required String content,
    bool isAnonymous = false,
    required double latitude,
    required double longitude,
    List<XFile> photos = const [],
  }) async {
    final form = FormData.fromMap({
      // "file anonymously": hides only who filed it
      'isAnonymous': isAnonymous.toString(),
      'content': content,
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'files': await _files(photos),
    });
    final res = await _api.post<Map<String, dynamic>>(
      '/complaint/account',
      body: form,
    );
    final complaint = asMap(res.data?['complaint']);
    return (
      referenceNo: asString(complaint['referenceNo']),
      status: asString(complaint['status']),
    );
  }

  /// Link a previously-filed complaint to the account —
  /// `POST /complaint/claim`.
  Future<String> claim({
    required String referenceNo,
    required String otp,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/complaint/claim',
      body: {'referenceNo': referenceNo, 'otp': otp},
    );
    return asString(
      res.data?['message'],
      fallback: 'Feedback linked to your account.',
    );
  }

  /// `GET /citizen/complaints` (auth) → the account's complaints.
  Future<List<Complaint>> myComplaints() async {
    final res = await _api.get<Map<String, dynamic>>('/citizen/complaints');
    return asMapList(res.data?['data']).map(Complaint.fromJson).toList();
  }

  /// `GET /complaint/:id` (auth) — full detail incl. responses + ratings.
  Future<Complaint> detail(int id, {int? currentUserId}) async {
    final res = await _api.get<Map<String, dynamic>>('/complaint/$id');
    return Complaint.fromJson(
      asMap(res.data?['data']),
      currentUserId: currentUserId,
    );
  }

  /// Add a citizen follow-up — `POST /response/respond` (multipart).
  Future<void> respond({
    required int complaintId,
    required String content,
    List<XFile> photos = const [],
  }) async {
    final form = FormData.fromMap({
      'complaintId': complaintId.toString(),
      'content': content,
      'files': await _files(photos),
    });
    await _api.post<dynamic>('/response/respond', body: form);
  }

  /// Cancel the citizen's own feedback until it is completed — `POST /complaint/:id/cancel`.
  Future<void> cancel(int id, {String? reason}) async {
    await _api.post<dynamic>(
      '/complaint/$id/cancel',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  /// Rate a staff response — `POST /response/rate`.
  Future<void> rateResponse(int responseId, int rate) async {
    await _api.post<dynamic>(
      '/response/rate',
      body: {'responseId': responseId, 'rate': rate},
    );
  }
}
