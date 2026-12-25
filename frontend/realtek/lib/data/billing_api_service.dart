import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class BillingApiException implements Exception {
  final String message;
  const BillingApiException(this.message);
  @override
  String toString() => message;
}

class PlanModel {
  final String id;
  final String name;
  final int price;
  final String color;
  final List<String> features;

  const PlanModel({
    required this.id,
    required this.name,
    required this.price,
    required this.color,
    required this.features,
  });

  factory PlanModel.fromJson(Map<String, dynamic> json) => PlanModel(
        id: json['id'] as String,
        name: json['name'] as String,
        price: (json['price'] as num).toInt(),
        color: json['color'] as String? ?? '#64748b',
        features: List<String>.from(json['features'] as List),
      );
}

class SubscriptionModel {
  final String plan;
  final String status;
  final DateTime? nextBillingDate;

  const SubscriptionModel({
    required this.plan,
    required this.status,
    this.nextBillingDate,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) =>
      SubscriptionModel(
        plan: json['plan'] as String? ?? 'free',
        status: json['status'] as String? ?? 'active',
        nextBillingDate: json['nextBillingDate'] != null
            ? DateTime.tryParse(json['nextBillingDate'] as String)
            : null,
      );
}

class BillingApiService {
  static const _base = kBaseUrl;

  static Future<List<PlanModel>> getPlans() async {
    try {
      final res = await http.get(Uri.parse('$_base/api/billing/plans'));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return (body['data'] as List)
            .map((e) => PlanModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      throw const BillingApiException('Failed to load plans');
    } on SocketException {
      throw const BillingApiException('Network error. Check your connection.');
    } on BillingApiException {
      rethrow;
    } catch (e) {
      throw BillingApiException('Unexpected error: $e');
    }
  }

  static Future<SubscriptionModel> getSubscription(String token) async {
    try {
      final res = await http.get(
        Uri.parse('$_base/api/billing/subscription'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return SubscriptionModel.fromJson(body['data'] as Map<String, dynamic>);
      }
      throw const BillingApiException('Failed to load subscription');
    } on SocketException {
      throw const BillingApiException('Network error. Check your connection.');
    } on BillingApiException {
      rethrow;
    } catch (e) {
      throw BillingApiException('Unexpected error: $e');
    }
  }

  static Future<Map<String, dynamic>> createOrder(
      String token, String planId) async {
    try {
      final res = await http.post(
        Uri.parse('$_base/api/billing/create-order'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'planId': planId}),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return body['data'] as Map<String, dynamic>;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      throw BillingApiException(
          body['message'] as String? ?? 'Failed to create order');
    } on SocketException {
      throw const BillingApiException('Network error. Check your connection.');
    } on BillingApiException {
      rethrow;
    } catch (e) {
      throw BillingApiException('Unexpected error: $e');
    }
  }

  static Future<SubscriptionModel> verifyPayment(
      String token, Map<String, String> paymentData) async {
    try {
      final res = await http.post(
        Uri.parse('$_base/api/billing/verify-payment'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(paymentData),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return SubscriptionModel.fromJson(body['data'] as Map<String, dynamic>);
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      throw BillingApiException(
          body['message'] as String? ?? 'Payment verification failed');
    } on SocketException {
      throw const BillingApiException('Network error. Check your connection.');
    } on BillingApiException {
      rethrow;
    } catch (e) {
      throw BillingApiException('Unexpected error: $e');
    }
  }
}
