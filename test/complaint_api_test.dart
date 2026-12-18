import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:peduliwarga/data/complaint_api.dart';

Map<String, dynamic> complaintJson({
  int id = 12,
  String status = 'Menunggu',
  bool hasCompletionPhoto = false,
  List<Map<String, dynamic>> history = const [],
}) =>
    {
      'id': id,
      'reporter_name': 'Mutiara Wahyuni',
      'title': 'Jalan berlubang',
      'category': 'Infrastruktur',
      'location': 'Jl. Melati',
      'description': 'Lubang jalan membahayakan pengendara.',
      'status': status,
      'response': '',
      'has_photo': false,
      'has_completion_photo': hasCompletionPhoto,
      'created_at': '2026-11-05 10:00:00',
      'history': history,
    };

void main() {
  test('loads complaint records and their status history from the API',
      () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/complaints');
        return http.Response(
          jsonEncode({
            'data': [
              complaintJson(history: [
                {
                  'status': 'Menunggu',
                  'note': 'Laporan diterima.',
                  'created_at': '2026-11-05 10:00:00',
                },
              ]),
            ],
          }),
          200,
        );
      }),
    );

    final complaints = await api.listComplaints();

    expect(complaints, hasLength(1));
    expect(complaints.single.id, 12);
    expect(complaints.single.history.single.status, 'Menunggu');
    expect(complaints.single.date, '05 Nov 2026');
  });

  test('logs in and sends the bearer token with authenticated requests',
      () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          expect(request.method, 'POST');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['email'], 'warga@example.com');
          return http.Response(
            jsonEncode({
              'data': {
                'token': 'issued-token',
                'user': {
                  'id': 7,
                  'name': 'Warga',
                  'email': 'warga@example.com',
                  'role': 'Warga',
                },
              },
            }),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer issued-token');
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    final session = await api.login(
      email: ' warga@example.com ',
      password: 'a-secure-password',
    );
    final complaints = await api.listComplaints();

    expect(session.user.role, 'Warga');
    expect(complaints, isEmpty);
  });

  test('creates an authenticated multipart complaint with submitted fields',
      () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(
            request.headers['content-type'], contains('multipart/form-data'));
        expect(request.body, contains('name="title"'));
        expect(request.body, contains('Lampu jalan mati'));
        expect(request.body, contains('name="photo"'));
        expect(request.body, contains('fake-image'));
        return http.Response(jsonEncode({'data': complaintJson(id: 13)}), 201);
      }),
    );
    api.setToken('session-token');

    final complaint = await api.createComplaint(
      title: 'Lampu jalan mati',
      category: 'Fasilitas Umum',
      location: 'Gang Mawar',
      description: 'Lampu tidak menyala.',
      photo: XFile.fromData(
        Uint8List.fromList('fake-image'.codeUnits),
        name: 'bukti.png',
        mimeType: 'image/png',
      ),
    );

    expect(complaint.id, 13);
  });

  test('loads the authorized completion photo endpoint', () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/complaints/12/completion-photo');
        expect(request.headers['authorization'], 'Bearer admin-token');
        return http.Response.bytes(
          Uint8List.fromList('completion-proof'.codeUnits),
          200,
        );
      }),
    );
    api.setToken('admin-token');

    final photo = await api.completionPhoto(12);

    expect(photo, Uint8List.fromList('completion-proof'.codeUnits));
  });

  test('updates status and returns the persisted history', () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/complaints/12/status');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['status'], 'Diproses');
        expect(body['response'], 'Petugas menuju lokasi.');
        return http.Response(
          jsonEncode({
            'data': complaintJson(
              status: 'Diproses',
              history: [
                {
                  'status': 'Menunggu',
                  'note': 'Laporan diterima.',
                  'created_at': '2026-11-05 10:00:00',
                },
                {
                  'status': 'Diproses',
                  'note': 'Petugas menuju lokasi.',
                  'created_at': '2026-11-05 11:00:00',
                },
              ],
            ),
          }),
          200,
        );
      }),
    );

    final updated = await api.updateStatus(
      id: 12,
      status: 'Diproses',
      response: 'Petugas menuju lokasi.',
    );

    expect(updated.status, 'Diproses');
    expect(updated.history, hasLength(2));
    expect(updated.history.last.note, 'Petugas menuju lokasi.');
  });

  test('uploads optional completion evidence with a status update', () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/complaints/12/status');
        expect(request.headers['authorization'], 'Bearer admin-token');
        expect(
          request.headers['content-type'],
          contains('multipart/form-data'),
        );
        expect(request.body, contains('name="status"'));
        expect(request.body, contains('Selesai'));
        expect(request.body, contains('name="completion_photo"'));
        expect(request.body, contains('completion-proof'));
        return http.Response(
          jsonEncode({
            'data': complaintJson(
              status: 'Selesai',
              hasCompletionPhoto: true,
            ),
          }),
          200,
        );
      }),
    );
    api.setToken('admin-token');

    final updated = await api.updateStatus(
      id: 12,
      status: 'Selesai',
      response: 'Laporan telah ditangani.',
      completionPhoto: XFile.fromData(
        Uint8List.fromList('completion-proof'.codeUnits),
        name: 'selesai.jpg',
        mimeType: 'image/jpeg',
      ),
    );

    expect(updated.status, 'Selesai');
    expect(updated.hasCompletionPhoto, isTrue);
  });

  test('shows API validation errors instead of treating them as success',
      () async {
    final api = ComplaintApi(
      baseUrl: 'http://localhost/api',
      client: MockClient((_) async => http.Response(
            jsonEncode({'error': 'title wajib diisi.'}),
            422,
          )),
    );

    expect(
      () => api.listComplaints(),
      throwsA(
        isA<ComplaintApiException>()
            .having((error) => error.message, 'message', contains('HTTP 422')),
      ),
    );
  });
}
