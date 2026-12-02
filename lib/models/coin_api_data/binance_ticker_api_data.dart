import 'package:home_dashboard/utils/safe_parse_int.dart';

class BinanceTickerApiData {
  final int id;
  final String name;
  final String symbol;
  final double percentChange24H;
  final double percentChange7D;
  final double priceUSD;
  final double priceBTC;

  BinanceTickerApiData(
    this.id,
    this.name,
    this.symbol,
    this.priceUSD,
    this.priceBTC,
    this.percentChange24H,
    this.percentChange7D,
  );

  static double _parseDouble(dynamic value, {double fallback = 0.0}) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value) ?? fallback;
    }
    return fallback;
  }

  factory BinanceTickerApiData.fromRollingJson({
    required Map<String, dynamic> ticker1d,
    Map<String, dynamic>? ticker7d,
    required double btcPriceUSD,
    int id = 0,
    String? name,
    String? coinSymbol,
  }) {
    final String pair = (ticker1d['symbol'] as String?) ?? '';
    final String resolvedSymbol = coinSymbol ??
        (pair.endsWith('USDT') ? pair.substring(0, pair.length - 4) : pair);
    final String resolvedName = name ?? resolvedSymbol;
    final int resolvedId = id != 0 ? id : (safeParseInt(ticker1d['id']) ?? 0);

    final double usdPrice = _parseDouble(ticker1d['lastPrice']);
    final double btcPrice = resolvedSymbol.toUpperCase() == 'BTC'
        ? 1.0
        : (btcPriceUSD > 0 ? usdPrice / btcPriceUSD : 0.0);
    final double change24H = _parseDouble(ticker1d['priceChangePercent']);
    final double change7D = _parseDouble(ticker7d?['priceChangePercent']);

    return BinanceTickerApiData(
      resolvedId,
      resolvedName,
      resolvedSymbol,
      usdPrice,
      btcPrice,
      change24H,
      change7D,
    );
  }
}
