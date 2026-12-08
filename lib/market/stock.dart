/// Static reference data for the 10 tradable instruments.
class Stock {
  const Stock(this.symbol, this.name, this.basePricePaise);

  final String symbol;
  final String name;

  /// Previous close used as the reference for change / change %.
  final int basePricePaise;
}

const List<Stock> kStocks = [
  Stock('RELIANCE', 'Reliance Industries', 128540),
  Stock('TCS', 'Tata Consultancy Services', 341055),
  Stock('INFY', 'Infosys', 158230),
  Stock('HDFCBANK', 'HDFC Bank', 174210),
  Stock('ICICIBANK', 'ICICI Bank', 129875),
  Stock('SBIN', 'State Bank of India', 81260),
  Stock('ITC', 'ITC', 41825),
  Stock('LT', 'Larsen & Toubro', 365490),
  Stock('BHARTIARTL', 'Bharti Airtel', 162035),
  Stock('AXISBANK', 'Axis Bank', 114580),
];

final Map<String, Stock> kStocksBySymbol = {
  for (final s in kStocks) s.symbol: s,
};

bool isKnownSymbol(String symbol) => kStocksBySymbol.containsKey(symbol);
