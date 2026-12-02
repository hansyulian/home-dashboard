import 'dart:convert';

import 'package:home_dashboard/models/coin_api_data/binance_ticker_api_data.dart';
import 'package:home_dashboard/models/coin_tracker_data.dart';
import 'package:home_dashboard/modules/coin_tracker_driver_base.dart';
import 'package:home_dashboard/utils/print_debug.dart';
import 'package:http/http.dart' as http;

class BinancePublicApiDriver extends CoinTrackerDriverBase {
  static const String _baseUrl =
      'https://data-api.binance.vision/api/v3/ticker'; //
  static const String _quoteAsset = 'USDT';

  final List<String> coinSymbols;

  BinancePublicApiDriver(this.coinSymbols);

  String _toPair(String symbol) => '${symbol.toUpperCase()}$_quoteAsset';

  String _stripQuote(String pair) {
    final upper = pair.toUpperCase();
    return upper.endsWith(_quoteAsset)
        ? upper.substring(0, upper.length - _quoteAsset.length)
        : upper;
  }

  Future<Map<String, Map<String, dynamic>>> _fetchWindow(
    List<String> pairs,
    String windowSize,
  ) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'symbols': jsonEncode(pairs),
        'windowSize': windowSize, //
      },
    );

    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw Exception(
        'Binance $windowSize request failed (${response.statusCode}):${response.body}',
      );
    }

    final List<dynamic> list = json.decode(response.body);
    final Map<String, Map<String, dynamic>> bySymbol = {};
    for (final entry in list) {
      if (entry is Map<String, dynamic> && entry['symbol'] is String) {
        bySymbol[entry['symbol'] as String] = entry;
      }
    }
    return bySymbol;
  }

  Future<List<BinanceTickerApiData>> safeRetrieve() async {
    if (coinSymbols.isEmpty) {
      return [];
    }

    final normalizedSymbols =
        coinSymbols.map((s) => s.toUpperCase()).toSet().toList();
    if (!normalizedSymbols.contains('BTC')) {
      normalizedSymbols.add('BTC');
    }

    final pairs = normalizedSymbols.map(_toPair).toList();

    try {
      final results = await Future.wait([
        _fetchWindow(pairs, '1d'), //
        _fetchWindow(pairs, '7d'), //
      ]);

      final map1d = results[0];
      final map7d = results[1];

      final btcTicker1d = map1d[_toPair('BTC')];
      final double btcPriceUSD = btcTicker1d != null
          ? (double.tryParse(btcTicker1d['lastPrice']?.toString() ?? '') ?? 0.0)
          : 0.0;

      final List<BinanceTickerApiData> records = [];

      for (final symbol in coinSymbols) {
        final upper = symbol.toUpperCase();
        final pair = _toPair(upper);
        final ticker1d = map1d[pair];
        if (ticker1d == null) {
          printDebug('No 1d ticker data found for $pair');
          continue;
        }

        final record = BinanceTickerApiData.fromRollingJson(
          ticker1d: ticker1d,
          ticker7d: map7d[pair],
          btcPriceUSD: btcPriceUSD,
          coinSymbol: _stripQuote(pair),
        );
        records.add(record);
      }

      return records;
    } catch (err) {
      printDebug('BinanceDriver error: $err');
      return [];
    }
  }

  @override
  Future<List<CoinTrackerData>> getAll() async {
    final records = await safeRetrieve();
    return records.map((record) {
      return CoinTrackerData(
        record.id,
        record.name,
        record.symbol,
        record.priceUSD,
        record.priceBTC,
        record.percentChange24H,
        record.percentChange7D,
      );
    }).toList();
  }
}
