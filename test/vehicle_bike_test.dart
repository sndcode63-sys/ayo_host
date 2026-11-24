import 'package:ayo_host/data/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Vehicle Bike Detection Tests', () {
    test('Vehicle with vehicle_type: BIKE is identified as bike', () {
      final json = {
        'id': 'v-bike-1',
        'make': 'Royal Enfield',
        'model': 'Classic 350',
        'year': 2023,
        'vehicle_type': 'BIKE',
        'body_type': 'Cruiser',
        'status': 'ACTIVE',
        'daily_rate_inr': 800,
      };

      final vehicle = Vehicle.fromJson(json);
      expect(vehicle.isBike, true);
      expect(vehicle.vehicleType, 'BIKE');
    });

    test('Vehicle with vehicleType: BIKE is identified as bike', () {
      final json = {
        'id': 'v-bike-2',
        'make': 'Yamaha',
        'model': 'MT-15',
        'year': 2024,
        'vehicleType': 'BIKE',
        'bodyType': 'Sports Bike',
        'status': 'ACTIVE',
        'daily_rate_inr': 1000,
      };

      final vehicle = Vehicle.fromJson(json);
      expect(vehicle.isBike, true);
    });

    test('Vehicle with body_type Scooter is identified as bike heuristic', () {
      final json = {
        'id': 'v-scooter-1',
        'make': 'Honda',
        'model': 'Activa 6G',
        'year': 2022,
        'body_type': 'Scooter',
        'status': 'ACTIVE',
        'daily_rate_inr': 500,
      };

      final vehicle = Vehicle.fromJson(json);
      expect(vehicle.isBike, true);
    });

    test('Vehicle with vehicle_type CAR is identified as car', () {
      final json = {
        'id': 'v-car-1',
        'make': 'Hyundai',
        'model': 'Creta',
        'year': 2023,
        'vehicle_type': 'CAR',
        'body_type': 'SUV',
        'status': 'ACTIVE',
        'daily_rate_inr': 2500,
      };

      final vehicle = Vehicle.fromJson(json);
      expect(vehicle.isBike, false);
    });

    test('Category filtering correctly separates cars and bikes', () {
      final list = [
        Vehicle.fromJson({'id': '1', 'make': 'Honda', 'model': 'Activa', 'vehicle_type': 'BIKE', 'status': 'ACTIVE', 'daily_rate_inr': 500}),
        Vehicle.fromJson({'id': '2', 'make': 'Toyota', 'model': 'Fortuner', 'vehicle_type': 'CAR', 'status': 'ACTIVE', 'daily_rate_inr': 4000}),
        Vehicle.fromJson({'id': '3', 'make': 'Royal Enfield', 'model': 'Hunter 350', 'body_type': 'Cruiser Bike', 'status': 'ACTIVE', 'daily_rate_inr': 900}),
      ];

      final bikes = list.where((v) => v.isBike).toList();
      final cars = list.where((v) => !v.isBike).toList();

      expect(bikes.length, 2);
      expect(cars.length, 1);
      expect(bikes[0].id, '1');
      expect(bikes[1].id, '3');
      expect(cars[0].id, '2');
    });
  });
}
