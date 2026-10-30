import 'dart:convert';
import 'dart:typed_data';

import 'package:banjir_sumbar/services/volunteer_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'pendaftaran mengirim semua nama field dan berkas sebagai multipart',
    () async {
      const fields = {
        'full_name': 'DATA UJI',
        'place_of_birth': 'Padang DATA UJI',
        'date_of_birth': '2000-02-29',
        'whatsapp': '081234567890',
        'email': 'uji@example.test',
        'domicile': 'DATA UJI',
        'social_media': 'https://example.test/uji',
        'skills': '',
        'motivation': 'DATA UJI alasan pendaftaran sintetis.',
        'consent': 'true',
      };
      final mock = MockClient((request) async {
        expect(request, isA<http.Request>());
        expect(request.url.origin, 'http://127.0.0.1:8001');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        final body = utf8.decode(request.bodyBytes);
        for (final entry in {
          'program_id': 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
          ...fields,
        }.entries) {
          expect(body, contains('name="${entry.key}"'));
          expect(body, contains(entry.value));
        }
        expect(body, contains('name="doc_ktp"; filename="synthetic.pdf"'));
        expect(body.toLowerCase(), contains('content-type: application/pdf'));
        return http.Response(
          jsonEncode({
            'success': true,
            'registration': {
              'id': 'vreg-bbbbbbbbbbbbbbbbbbbbbbbb',
              'status': 'received',
            },
          }),
          201,
        );
      });
      addTearDown(mock.close);

      await VolunteerApiClient(client: mock).submitRegistration(
        programId: 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
        fields: fields,
        documents: {
          'doc_ktp': (
            name: 'synthetic.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList([37, 80, 68, 70]),
          ),
        },
      );
    },
  );

  test('respons validasi mempertahankan rincian field dari server', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Validasi pendaftaran gagal.',
          'errors': {
            'date_of_birth': 'Tanggal lahir tidak boleh di masa depan.',
          },
        }),
        422,
      ),
    );
    addTearDown(mock.close);
    await expectLater(
      VolunteerApiClient(client: mock).submitRegistration(
        programId: 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
        fields: const {},
      ),
      throwsA(
        isA<VolunteerApiException>().having(
          (error) => error.fieldErrors['date_of_birth'],
          'date of birth validation error',
          'Tanggal lahir tidak boleh di masa depan.',
        ),
      ),
    );
  });

  test(
    'respons server tanpa field error tetap mempertahankan alasan umumnya',
    () async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({'success': false, 'message': 'Program sudah ditutup.'}),
          409,
        ),
      );
      addTearDown(mock.close);
      await expectLater(
        VolunteerApiClient(client: mock).submitRegistration(
          programId: 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
          fields: const {},
        ),
        throwsA(
          isA<VolunteerApiException>().having(
            (error) => error.message,
            'server message',
            'Program sudah ditutup.',
          ),
        ),
      );
    },
  );

  test(
    'respons success tanpa ID pendaftaran tidak dianggap tersimpan',
    () async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'registration': {'status': 'received'},
          }),
          201,
        ),
      );
      addTearDown(mock.close);
      await expectLater(
        VolunteerApiClient(client: mock).submitRegistration(
          programId: 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
          fields: const {},
        ),
        throwsA(
          isA<VolunteerApiException>().having(
            (error) => error.message,
            'missing receipt error',
            contains('belum mengonfirmasi penyimpanan'),
          ),
        ),
      );
    },
  );

  test('kegagalan transport multipart menyebut jaringan/CORS dengan jelas', () async {
    final mock = MockClient((_) async {
      throw http.ClientException('XMLHttpRequest error');
    });
    addTearDown(mock.close);

    await expectLater(
      VolunteerApiClient(client: mock).submitRegistration(
        programId: 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa',
        fields: const {'full_name': 'DATA UJI'},
        documents: {
          'doc_ktp': (
            name: 'synthetic.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList([37, 80, 68, 70]),
          ),
        },
      ),
      throwsA(
        isA<VolunteerApiException>().having(
          (error) => error.message,
          'transport explanation',
          allOf(contains('CORS'), contains('pilihan dokumen tetap tersedia')),
        ),
      ),
    );
  });
}
