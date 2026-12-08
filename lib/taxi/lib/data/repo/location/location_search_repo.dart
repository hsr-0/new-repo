import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:cosmetic_store/taxi/lib/data/services/api_client.dart';

class LocationSearchRepo {
  final ApiClient apiClient;
  // تأكد أن هذا الرابط هو رابط سيرفرك الصحيح
  final String _myServerBaseUrl = "https://taxi.beytei.com/api";

  LocationSearchRepo({required this.apiClient});

  Future<dynamic> searchAddressByLocationName({
    required String text,
    required Position? position,
    double? pickupLat, double? pickupLng,
  }) async {
    // تجهيز الرابط
    String url = '$_myServerBaseUrl/local-search?q=${Uri.encodeComponent(text)}';
    final lat = pickupLat ?? position?.latitude;
    final lng = pickupLng ?? position?.longitude;
    if (lat != null && lng != null) {
      url += '&lat=$lat&lng=$lng';
    }

    print("🚀 [Repo] جاري البحث: $url");

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
      ).timeout(const Duration(seconds: 8));

      print("📡 [Repo] كود الاستجابة: ${response.statusCode}");
      print("📦 [Repo] البيانات الخام: ${response.body}");

      if (response.statusCode == 200) {
        final decodedResponse = jsonDecode(utf8.decode(response.bodyBytes));

        // نقبل success أو إذا كانت البيانات موجودة مباشرة
        if (decodedResponse['status'] == 'success' || decodedResponse['data'] != null) {
          final List<dynamic> localData = decodedResponse['data'] ?? [];
          print("✅ [Repo] وجدنا ${localData.length} نتيجة");

          return {'features': _convertLocalDataToMapboxFormat(localData)};
        }
      }
    } catch (e) {
      print("🔥 [Repo] خطأ في الاتصال: $e");
    }

    throw StateError('Local search unavailable');
  }

  Future<String?> getActualAddress(double lat, double lng) async {
    final url = '$_myServerBaseUrl/get-location-info?lat=$lat&lng=$lng';
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {"Accept": "application/json"},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded['status'] == 'success') {
          final data = decoded['data'];
          return data['full_address'] ?? data['name'];
        }
      }
    } catch (e) {
      print("❌ [Repo] خطأ العنوان: $e");
    }
    return "موقع محدد";
  }

  List<dynamic> _convertLocalDataToMapboxFormat(List<dynamic> localData) {
    return localData.map((place) {
      // تحويل آمن للأرقام
      double lat = double.tryParse(place['lat'].toString()) ?? 0.0;
      double lng = double.tryParse(place['lng'].toString()) ?? 0.0;

      return {
        "id": place['id'].toString(),
        "place_name": place['place_name'],
        "description": [place['place_name'], place['neighborhood'], place['city']].whereType<String>().where((s) => s.trim().isNotEmpty).toSet().join('، '),
        "center": [lng, lat],
        "geometry": {
          "coordinates": [lng, lat]
        },
        // علامة مميزة جداً لنلتقطها في الكنترولر
        "source": "MY_SERVER"
      };
    }).toList();
  }
}
