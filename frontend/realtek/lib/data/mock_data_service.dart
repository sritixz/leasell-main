import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lead_model.dart';
import '../models/listing_model.dart';
import '../models/match_model.dart';

class MockDataService {
  // Cached data
  static List<ListingModel>? _listings;
  static List<LeadModel>? _leads;
  static List<MatchModel>? _matches;
  static MatchDetailModel? _matchDetail;
  static List<ScoreBreakdown>? _scoreBreakdown;
  static String? _totalScore;
  static double? _totalBarValue;
  static String? _highlightTitle;
  static String? _highlightSubtitle;

  // ---- LISTINGS ----
  static Future<List<ListingModel>> getListings() async {
    if (_listings != null) return _listings!;
    final jsonStr = await rootBundle.loadString('assets/data/listings.json');
    final List<dynamic> jsonList = json.decode(jsonStr);
    _listings = jsonList.map((e) => ListingModel.fromJson(e)).toList();
    return _listings!;
  }

  static Future<List<ListingModel>> getListingsByType(String classification) async {
    final all = await getListings();
    return all.where((l) => l.classification == classification).toList();
  }

  // ---- LEADS ----
  static Future<List<LeadModel>> getLeads() async {
    if (_leads != null) return _leads!;
    final jsonStr = await rootBundle.loadString('assets/data/leads.json');
    final List<dynamic> jsonList = json.decode(jsonStr);
    _leads = jsonList.map((e) => LeadModel.fromJson(e)).toList();
    return _leads!;
  }

  static Future<List<LeadModel>> getLeadsByType(String classification) async {
    final all = await getLeads();
    return all.where((l) => l.classification == classification).toList();
  }

  // ---- MATCHES ----
  static Future<List<MatchModel>> getMatches() async {
    if (_matches != null) return _matches!;
    await _loadMatchData();
    return _matches!;
  }

  static Future<MatchDetailModel> getMatchDetail() async {
    if (_matchDetail != null) return _matchDetail!;
    await _loadMatchData();
    return _matchDetail!;
  }

  static Future<List<ScoreBreakdown>> getScoreBreakdown() async {
    if (_scoreBreakdown != null) return _scoreBreakdown!;
    await _loadMatchData();
    return _scoreBreakdown!;
  }

  static Future<String> getTotalScore() async {
    if (_totalScore != null) return _totalScore!;
    await _loadMatchData();
    return _totalScore!;
  }

  static Future<double> getTotalBarValue() async {
    if (_totalBarValue != null) return _totalBarValue!;
    await _loadMatchData();
    return _totalBarValue!;
  }

  static Future<String> getHighlightTitle() async {
    if (_highlightTitle != null) return _highlightTitle!;
    await _loadMatchData();
    return _highlightTitle!;
  }

  static Future<String> getHighlightSubtitle() async {
    if (_highlightSubtitle != null) return _highlightSubtitle!;
    await _loadMatchData();
    return _highlightSubtitle!;
  }

  static Future<void> _loadMatchData() async {
    final jsonStr = await rootBundle.loadString('assets/data/matches.json');
    final Map<String, dynamic> data = json.decode(jsonStr);

    final List<dynamic> matchList = data['matches'];
    _matches = matchList.map((e) => MatchModel.fromJson(e)).toList();

    _matchDetail = MatchDetailModel.fromJson(data['matchDetail']);

    _totalScore = data['totalScore'] ?? '92%';
    _totalBarValue = (data['totalBarValue'] ?? 0.92).toDouble();
    _highlightTitle = data['highlightTitle'] ?? '';
    _highlightSubtitle = data['highlightSubtitle'] ?? '';

    // Score breakdown is inside matchDetail
    _scoreBreakdown = _matchDetail!.scoreBreakdown;
  }
}
