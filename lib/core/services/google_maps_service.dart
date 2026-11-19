import 'dart:convert';
import 'package:http/http.dart' as http;
import 'logger_service.dart';

/// Representation of a location result returned from Google Maps.
class GooglePlaceResult {
  const GooglePlaceResult({
    required this.formattedAddress,
    required this.lat,
    required this.lng,
    this.placeId = '',
    this.pincode = '',
    this.city = '',
    this.state = '',
    this.area = '',
  });

  final String formattedAddress;
  final double lat;
  final double lng;
  final String placeId;
  final String pincode;
  final String city;
  final String state;
  final String area;
}

class GoogleMapsService {
  GoogleMapsService._();
  static final GoogleMapsService instance = GoogleMapsService._();

  static const String apiKey = 'AIzaSyD62ToQvG_TFAuY6lePotcDPKhAwKV-hXo';

  /// Searches for places matching [query] using Google Geocoding API (filtered to India).
  Future<List<GooglePlaceResult>> searchPlaces(String query) async {
    final clean = query.trim();
    if (clean.length < 2) return [];

    try {
      final uri = Uri.parse(
        'https://maps.googleapis.com/maps/api/geocode/json?address=${Uri.encodeComponent(clean)}&components=country:in&key=$apiKey',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final status = data['status'] as String? ?? '';
      if (status != 'OK') return [];

      final results = data['results'] as List<dynamic>? ?? [];
      final list = <GooglePlaceResult>[];

      for (final item in results) {
        if (item is! Map<String, dynamic>) continue;
        final formatted = (item['formatted_address'] as String? ?? '').trim();
        final geom = item['geometry'] as Map<String, dynamic>? ?? {};
        final loc = geom['location'] as Map<String, dynamic>? ?? {};
        final lat = (loc['lat'] as num?)?.toDouble() ?? 0.0;
        final lng = (loc['lng'] as num?)?.toDouble() ?? 0.0;
        if (lat == 0.0 && lng == 0.0) continue;

        String pin = '';
        String city = '';
        String state = '';
        String area = '';

        final components = item['address_components'] as List<dynamic>? ?? [];
        for (final comp in components) {
          if (comp is! Map<String, dynamic>) continue;
          final types = List<String>.from(comp['types'] as List? ?? []);
          final longName = comp['long_name'] as String? ?? '';

          if (types.contains('postal_code')) {
            pin = longName;
          } else if (types.contains('locality')) {
            city = longName;
          } else if (types.contains('administrative_area_level_1')) {
            state = longName;
          } else if (types.contains('sublocality') || types.contains('sublocality_level_1')) {
            area = longName;
          }
        }

        list.add(
          GooglePlaceResult(
            formattedAddress: formatted,
            lat: lat,
            lng: lng,
            placeId: item['place_id'] as String? ?? '',
            pincode: pin,
            city: city,
            state: state,
            area: area,
          ),
        );
      }

      return list;
    } catch (e) {
      LoggerService.warning('[GoogleMapsService] searchPlaces error: $e');
      return [];
    }
  }

  /// Reverse geocodes coordinates [lat], [lng] into a readable address + pincode + city.
  Future<GooglePlaceResult?> reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://maps.googleapis.com/maps/api/geocode/json?latlng=$lat,$lng&key=$apiKey',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') return null;

      final results = data['results'] as List<dynamic>? ?? [];
      if (results.isEmpty) return null;

      // Find the most detailed street address or rooftop result first
      Map<String, dynamic> chosen = results.first as Map<String, dynamic>;
      for (final r in results) {
        if (r is! Map<String, dynamic>) continue;
        final types = List<String>.from(r['types'] as List? ?? []);
        if (types.contains('street_address') || types.contains('premise') || types.contains('subpremise')) {
          chosen = r;
          break;
        }
      }

      final formatted = (chosen['formatted_address'] as String? ?? '').trim();
      String pin = '';
      String city = '';
      String state = '';
      String area = '';

      final components = chosen['address_components'] as List<dynamic>? ?? [];
      for (final comp in components) {
        if (comp is! Map<String, dynamic>) continue;
        final types = List<String>.from(comp['types'] as List? ?? []);
        final longName = comp['long_name'] as String? ?? '';

        if (types.contains('postal_code')) {
          pin = longName;
        } else if (types.contains('locality')) {
          city = longName;
        } else if (types.contains('administrative_area_level_1')) {
          state = longName;
        } else if (types.contains('sublocality') || types.contains('sublocality_level_1')) {
          area = longName;
        }
      }

      // If pin wasn't in chosen, search other results
      if (pin.isEmpty) {
        for (final r in results) {
          if (r is! Map<String, dynamic>) continue;
          final comps = r['address_components'] as List<dynamic>? ?? [];
          for (final c in comps) {
            if (c is! Map<String, dynamic>) continue;
            final types = List<String>.from(c['types'] as List? ?? []);
            if (types.contains('postal_code')) {
              pin = c['long_name'] as String? ?? '';
              break;
            }
          }
          if (pin.isNotEmpty) break;
        }
      }

      return GooglePlaceResult(
        formattedAddress: formatted,
        lat: lat,
        lng: lng,
        placeId: chosen['place_id'] as String? ?? '',
        pincode: pin,
        city: city,
        state: state,
        area: area,
      );
    } catch (e) {
      LoggerService.warning('[GoogleMapsService] reverseGeocode error: $e');
      return null;
    }
  }

  /// Generates a Google Maps Static Map image URL for a given coordinate.
  static String staticMapUrl(double lat, double lng, {int width = 600, int height = 260, int zoom = 16}) {
    return 'https://maps.googleapis.com/maps/api/staticmap?center=$lat,$lng&zoom=$zoom&size=${width}x$height&scale=2&markers=color:red%7C$lat,$lng&key=$apiKey';
  }
}
