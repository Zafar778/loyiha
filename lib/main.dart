// Full merged main.dart with charts integrated (Portfolio / BTC / ETH)
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const CryptoFullApp());

class CryptoFullApp extends StatefulWidget {
  const CryptoFullApp({super.key});
  @override
  State<CryptoFullApp> createState() => _CryptoFullAppState();
}

class _CryptoFullAppState extends State<CryptoFullApp> {
  bool _dark = true;
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Crypto Wallet Full',
      debugShowCheckedModeBanner: false,
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(brightness: Brightness.light, colorSchemeSeed: Colors.deepPurple),
      darkTheme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: Colors.deepPurple),
      home: LoginPage(onToggleTheme: () => setState(() => _dark = !_dark), isDark: _dark),
    );
  }
}

/// -------------------- LOGIN --------------------
class LoginPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDark;
  const LoginPage({super.key, required this.onToggleTheme, required this.isDark});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _pinCtl = TextEditingController();
  bool _hide = true;
  String _storedPin = '1234'; // default PIN

  @override
  void initState() {
    super.initState();
    _loadStoredPin();
  }

  Future<void> _loadStoredPin() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _storedPin = p.getString('pin') ?? '1234';
    });
  }

  void _tryLogin() {
    final entered = _pinCtl.text.trim();
    if (entered == _storedPin) {
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => HomePage(onToggleTheme: widget.onToggleTheme, isDark: widget.isDark)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Noto‘g‘ri PIN')));
    }
  }

  void _setPinDialog() {
    final ctl = TextEditingController();
    showDialog(context: context, builder: (c) {
      return AlertDialog(
        title: const Text('Yangi PIN o‘rnatish'),
        content: TextField(controller: ctl, keyboardType: TextInputType.number, obscureText: true, decoration: const InputDecoration(hintText: '4+ raqam')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Bekor')),
          ElevatedButton(onPressed: () async {
            final newPin = ctl.text.trim();
            if (newPin.length < 4) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kamida 4 belgidan iborat PIN'))); return; }
            final p = await SharedPreferences.getInstance();
            await p.setString('pin', newPin);
            setState(() => _storedPin = newPin);
            Navigator.pop(c);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN saqlandi')));
          }, child: const Text('Saqlash')),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.currency_bitcoin, size: 90),
            const SizedBox(height: 12),
            Text('Crypto Wallet', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 18),
            TextField(controller: _pinCtl, obscureText: _hide, keyboardType: TextInputType.number, decoration: InputDecoration(
              labelText: 'PIN', prefixIcon: const Icon(Icons.lock),
              suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)),
              border: const OutlineInputBorder(),
            )),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton(onPressed: _tryLogin, child: const Text('Kirish'))),
              const SizedBox(width: 8),
              IconButton(onPressed: _setPinDialog, icon: const Icon(Icons.settings)),
              IconButton(onPressed: widget.onToggleTheme, icon: Icon(widget.isDark ? Icons.dark_mode : Icons.light_mode)),
            ])
          ]),
        ),
      )),
    );
  }
}

/// -------------------- HOME --------------------
class HomePage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDark;
  const HomePage({super.key, required this.onToggleTheme, required this.isDark});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  // balances
  double uzs = 10_000_000; // 10 mln start
  double btc = 0.0;
  double eth = 0.0;

  // rates UZS per 1 coin (demo defaults)
  double rateBtc = 650_000_000;
  double rateEth = 30_000_000;
  double rateUsd = 12_500;

  // transaction list
  final List<Tx> txs = [];

  // history lists
  final List<double> history = [];     // portfolio total UZS
  final List<double> btcHistory = [];  // BTC value in UZS
  final List<double> ethHistory = [];  // ETH value in UZS

  // loading
  bool loadingRates = false;

  @override
  void initState() {
    super.initState();
    _loadState().then((_) => _refreshRates());
  }

  Future<void> _loadState() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      uzs = p.getDouble('uzs') ?? uzs;
      btc = p.getDouble('btc') ?? btc;
      eth = p.getDouble('eth') ?? eth;
      rateBtc = p.getDouble('rateBtc') ?? rateBtc;
      rateEth = p.getDouble('rateEth') ?? rateEth;
      rateUsd = p.getDouble('rateUsd') ?? rateUsd;
      final raw = p.getStringList('tx') ?? [];
      txs.clear();
      txs.addAll(raw.map((s) => Tx.fromJson(jsonDecode(s))));
      history.clear();
      history.addAll((p.getStringList('hist') ?? [uzs.toString()]).map((s) => double.tryParse(s) ?? uzs));
      btcHistory.clear();
      btcHistory.addAll((p.getStringList('btcHist') ?? [(btc * rateBtc).toString()]).map((s) => double.tryParse(s) ?? (btc * rateBtc)));
      ethHistory.clear();
      ethHistory.addAll((p.getStringList('ethHist') ?? [(eth * rateEth).toString()]).map((s) => double.tryParse(s) ?? (eth * rateEth)));
    });
  }

  Future<void> _saveState() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('uzs', uzs);
    await p.setDouble('btc', btc);
    await p.setDouble('eth', eth);
    await p.setDouble('rateBtc', rateBtc);
    await p.setDouble('rateEth', rateEth);
    await p.setDouble('rateUsd', rateUsd);
    await p.setStringList('tx', txs.map((t) => jsonEncode(t.toJson())).toList());
    await p.setStringList('hist', history.map((d) => d.toString()).toList());
    await p.setStringList('btcHist', btcHistory.map((d) => d.toString()).toList());
    await p.setStringList('ethHist', ethHistory.map((d) => d.toString()).toList());
  }

  double get totalUzs => uzs + btc * rateBtc + eth * rateEth;

  Future<void> _refreshRates() async {
    setState(() => loadingRates = true);
    try {
      // CoinGecko prices in USD (attempt). If network fails keep demo rates.
      final cg = await http.get(Uri.parse('https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum&vs_currencies=usd'));
      if (cg.statusCode == 200) {
        final j = jsonDecode(cg.body);
        final usdBtc = (j['bitcoin']['usd'] as num).toDouble();
        final usdEth = (j['ethereum']['usd'] as num).toDouble();
        // fetch UZS per USD
        final ex = await http.get(Uri.parse('https://api.exchangerate.host/latest?base=USD&symbols=UZS'));
        double uzsPerUsd = rateUsd;
        if (ex.statusCode == 200) {
          final ej = jsonDecode(ex.body);
          final rates = ej['rates'];
          uzsPerUsd = (rates['UZS'] as num).toDouble();
        }
        setState(() {
          rateUsd = uzsPerUsd;
          rateBtc = usdBtc * rateUsd;
          rateEth = usdEth * rateUsd;
        });
      }
    } catch (_) {
      // keep demo rates if request fails
    } finally {
      setState(() => loadingRates = false);
      _appendHistory(); // update charts
      _saveState();
    }
  }

  void _appendHistory() {
    final t = totalUzs;
    setState(() {
      history.add(t);
      btcHistory.add(btc * rateBtc);
      ethHistory.add(eth * rateEth);
    });
    if (history.length > 60) {
      history.removeAt(0);
      btcHistory.removeAt(0);
      ethHistory.removeAt(0);
    }
  }

  void _recordTx(String title, String note, double deltaUzs, {double dBtc = 0, double dEth = 0, bool successDialog = false}) {
    final t = Tx(time: DateTime.now(), title: title, note: note, deltaUzs: deltaUzs, dBtc: dBtc, dEth: dEth);
    setState(() {
      txs.insert(0, t);
    });
    _appendHistory();
    _saveState();
    if (successDialog) _showSuccessPopup();
  }

  void _buy(String coin, double uzsAmount) {
    if (uzsAmount <= 0) return;
    if (uzsAmount > uzs) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mablag‘ yetarli emas'))); return; }
    if (coin == 'BTC') {
      final got = uzsAmount / rateBtc;
      setState(() { uzs -= uzsAmount; btc += got; });
      _recordTx('BTC sotib olindi', '${_fmt(uzsAmount)} so‘mga BTC olindi', -uzsAmount, dBtc: got, successDialog: true);
    } else if (coin == 'ETH') {
      final got = uzsAmount / rateEth;
      setState(() { uzs -= uzsAmount; eth += got; });
      _recordTx('ETH sotib olindi', '${_fmt(uzsAmount)} so‘mga ETH olindi', -uzsAmount, dEth: got, successDialog: true);
    }
  }

  void _sell(String coin, double coinAmount) {
    if (coinAmount <= 0) return;
    if (coin == 'BTC') {
      if (btc < coinAmount) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('BTC yetarli emas'))); return; }
      final inc = coinAmount * rateBtc;
      setState(() { btc -= coinAmount; uzs += inc; });
      _recordTx('BTC sotildi', '${coinAmount.toStringAsFixed(6)} BTC sotildi', inc, dBtc: -coinAmount, successDialog: true);
    } else if (coin == 'ETH') {
      if (eth < coinAmount) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ETH yetarli emas'))); return; }
      final inc = coinAmount * rateEth;
      setState(() { eth -= coinAmount; uzs += inc; });
      _recordTx('ETH sotildi', '${coinAmount.toStringAsFixed(6)} ETH sotildi', inc, dEth: -coinAmount, successDialog: true);
    }
  }

  void _topUp(double amount) {
    if (amount <= 0) return;
    setState(() { uzs += amount; });
    _recordTx('UZS to‘ldirildi', '${_fmt(amount)} so‘m qo‘shildi', amount, successDialog: true);
  }

  Future<void> _showSuccessPopup() async {
    if (!mounted) return;
    await showDialog(context: context, builder: (c) {
      return const SuccessDialog();
    });
  }

  void _openBuySell() {
    showModalBottomSheet(context: context, isScrollControlled: true, builder: (c) => BuySellSheet(onBuy: _buy, onSell: _sell, rateBtc: rateBtc, rateEth: rateEth));
  }

  void _openProfile() {
    Navigator.push(context, MaterialPageRoute(builder: (c) => ProfilePage(name: 'Zafar', walletId: '0xA1B2C3', uzs: uzs, btc: btc, eth: eth, rateBtc: rateBtc, rateEth: rateEth, rateUsd: rateUsd, onTopUp: _topUp)));
  }

  @override
  Widget build(BuildContext context) {
    final total = totalUzs;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Crypto Wallet'),
          actions: [
            IconButton(onPressed: _refreshRates, icon: loadingRates ? const SizedBox(width:24,height:24,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.refresh)),
            IconButton(onPressed: _openProfile, icon: const Icon(Icons.person)),
            IconButton(onPressed: widget.onToggleTheme, icon: Icon(widget.isDark ? Icons.dark_mode : Icons.light_mode)),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: "Portfel"),
              Tab(text: "BTC"),
              Tab(text: "ETH"),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(onPressed: _openBuySell, icon: const Icon(Icons.swap_vert), label: const Text('Buy / Sell')),
        body: TabBarView(
          children: [
            _portfolioView(total),
            _chartView(title: "BTC grafigi (UZS)", hist: btcHistory, color: Colors.orange),
            _chartView(title: "ETH grafigi (UZS)", hist: ethHistory, color: Colors.green),
          ],
        ),
      ),
    );
  }

  Widget _portfolioView(double total) {
    return RefreshIndicator(
      onRefresh: _refreshRates,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Umumiy portfel', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('${_fmt(total)} so‘m', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('BTC: ${btc.toStringAsFixed(6)}  •  ETH: ${eth.toStringAsFixed(5)}  •  UZS: ${_fmt(uzs)}'),
        ]))),
        const SizedBox(height: 12),
        SizedBox(height: 220, child: _buildChart(history, Colors.deepPurple)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => _buy('BTC', 1_000_000), child: const Text('+1 mln so‘m → BTC'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.tonal(onPressed: () => _buy('ETH', 1_000_000), child: const Text('+1 mln so‘m → ETH'))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _sell('BTC', 0.001), child: const Text('0.001 BTC → UZS'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => _sell('ETH', 0.01), child: const Text('0.01 ETH → UZS'))),
        ]),
        const SizedBox(height: 16),
        Text('📜 Tranzaksiyalar', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (txs.isEmpty) const ListTile(leading: Icon(Icons.history), title: Text('Tranzaksiyalar yo‘q'))
        else ...txs.map((t) => ListTile(
          leading: Icon(t.deltaUzs >= 0 ? Icons.arrow_downward : Icons.arrow_upward, color: t.deltaUzs >= 0 ? Colors.green : Colors.red),
          title: Text(t.title),
          subtitle: Text(t.note),
          trailing: Text(_shortTime(t.time)),
        )),
      ]),
    );
  }

  Widget _chartView({required String title, required List<double> hist, required Color color}) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Expanded(child: _buildChart(hist, color)),
      ]),
    );
  }

  Widget _buildChart(List<double> data, Color color) {
    if (data.isEmpty) return const Center(child: Text('Grafik uchun ma\'lumot yo‘q'));
    final spots = data.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value / 1e6)).toList();
    return LineChart(LineChartData(
      gridData: FlGridData(show: true),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      lineBarsData: [LineChartBarData(isCurved: true, spots: spots, color: color, barWidth: 3)],
      borderData: FlBorderData(show: true),
      lineTouchData: LineTouchData(enabled: true),
    ));
  }

  String _shortTime(DateTime t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
}

class Tx {
  final DateTime time;
  final String title;
  final String note;
  final double deltaUzs;
  final double dBtc;
  final double dEth;
  Tx({required this.time, required this.title, required this.note, required this.deltaUzs, required this.dBtc, required this.dEth});
  Map<String, dynamic> toJson() => {'time': time.toIso8601String(), 'title': title, 'note': note, 'deltaUzs': deltaUzs, 'dBtc': dBtc, 'dEth': dEth};
  static Tx fromJson(Map<String, dynamic> j) => Tx(
      time: DateTime.parse(j['time']),
      title: j['title'],
      note: j['note'],
      deltaUzs: (j['deltaUzs'] as num).toDouble(),
      dBtc: (j['dBtc'] as num).toDouble(),
      dEth: (j['dEth'] as num).toDouble()
  );
}

/// ---------- BUY/SELL BOTTOM SHEET ----------
class BuySellSheet extends StatefulWidget {
  final void Function(String, double) onBuy;
  final void Function(String, double) onSell;
  final double rateBtc, rateEth;
  const BuySellSheet({super.key, required this.onBuy, required this.onSell, required this.rateBtc, required this.rateEth});
  @override
  State<BuySellSheet> createState() => _BuySellSheetState();
}

class _BuySellSheetState extends State<BuySellSheet> {
  String coin = 'BTC';
  final buyCtl = TextEditingController(text: '1000000');
  final sellCtl = TextEditingController(text: '0.001');

  @override
  Widget build(BuildContext context) {
    final buyUzs = double.tryParse(buyCtl.text.replaceAll(' ', '')) ?? 0.0;
    final willGet = coin == 'BTC' ? (buyUzs / widget.rateBtc) : (buyUzs / widget.rateEth);
    final sellCoin = double.tryParse(sellCtl.text.replaceAll(' ', '')) ?? 0.0;
    final willGetUzs = coin == 'BTC' ? (sellCoin * widget.rateBtc) : (sellCoin * widget.rateEth);

    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, top: 12, bottom: MediaQuery.of(context).viewInsets.bottom + 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ChoiceChip(label: const Text('BTC'), selected: coin=='BTC', onSelected: (s) => setState(() => coin='BTC')),
          const SizedBox(width: 8),
          ChoiceChip(label: const Text('ETH'), selected: coin=='ETH', onSelected: (s) => setState(() => coin='ETH')),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: buyCtl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'UZS (buy)'))),
          const SizedBox(width: 8),
          FilledButton(onPressed: () { Navigator.pop(context); widget.onBuy(coin, buyUzs); }, child: const Text('Buy')),
        ]),
        Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top:8), child: Text('≈ ${willGet.toStringAsFixed(6)} $coin'))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: sellCtl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Coin (sell)'))),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: () { Navigator.pop(context); widget.onSell(coin, sellCoin); }, child: const Text('Sell')),
        ]),
        Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top:8), child: Text('≈ ${_fmt(willGetUzs)} so\'m'))),
        const SizedBox(height: 8),
        Text('1 $coin ≈ ${_fmt(coin=='BTC' ? widget.rateBtc : widget.rateEth)} so\'m'),
      ]),
    );
  }
}

/// ---------- PROFILE PAGE ----------
class ProfilePage extends StatelessWidget {
  final String name;
  final String walletId;
  final double uzs, btc, eth, rateBtc, rateEth, rateUsd;
  final void Function(double) onTopUp;
  const ProfilePage({super.key, required this.name, required this.walletId, required this.uzs, required this.btc, required this.eth, required this.rateBtc, required this.rateEth, required this.rateUsd, required this.onTopUp});

  @override
  Widget build(BuildContext context) {
    final total = uzs + btc*rateBtc + eth*rateEth;
    final topUpCtl = TextEditingController(text: '500000');
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [ const CircleAvatar(radius:36, child: Icon(Icons.person, size:36)), const SizedBox(width:12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: Theme.of(context).textTheme.titleMedium), Text('Wallet: $walletId', style: const TextStyle(fontSize:12))]))]),
        const SizedBox(height:12),
        Card(child: ListTile(title: const Text('Umumiy balans'), subtitle: Text('${_fmt(total)} so\'m'), trailing: Text('${(total/rateUsd).toStringAsFixed(2)} \$'))),
        const SizedBox(height:8),
        ListTile(leading: const Icon(Icons.account_balance_wallet), title: const Text('UZS balans'), trailing: Text(_fmt(uzs))),
        ListTile(leading: const Icon(Icons.currency_bitcoin), title: const Text('BTC balans'), trailing: Text(btc.toStringAsFixed(6))),
        ListTile(leading: const Icon(Icons.token), title: const Text('ETH balans'), trailing: Text(eth.toStringAsFixed(5))),
        const SizedBox(height:12),
        TextField(controller: topUpCtl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'To‘ldirish (UZS)', border: OutlineInputBorder())),
        const SizedBox(height:8),
        FilledButton(onPressed: () { final v = double.tryParse(topUpCtl.text) ?? 0; if (v>0) { onTopUp(v); Navigator.pop(context); } }, child: const Text('To‘ldirish')),
      ]),
    );
  }
}

/// ---------- SUCCESS DIALOG (no JSON) ----------
class SuccessDialog extends StatefulWidget {
  const SuccessDialog({super.key});
  @override
  State<SuccessDialog> createState() => _SuccessDialogState();
}
class _SuccessDialogState extends State<SuccessDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _s;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _s = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
    _c.forward();
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) Navigator.pop(context);
    });
  }
  @override void dispose(){ _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Center(child: ScaleTransition(scale: _s, child: Material(borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.all(20), width: 280, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.green.shade600), padding: const EdgeInsets.all(12), child: const Icon(Icons.check, color: Colors.white, size: 44)),
      const SizedBox(height: 12),
      const Text('Success!', style: TextStyle(fontSize:20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Tranzaksiya muvaffaqiyatli amalga oshirildi', textAlign: TextAlign.center),
    ])))));
  }
}

/// ---------- HELPERS ----------
String _fmt(double v) {
  final s = v.toStringAsFixed(0);
  final buf = StringBuffer();
  int cnt = 0;
  for (int i = s.length - 1; i >= 0; i--) {
    buf.write(s[i]);
    cnt++;
    if (cnt % 3 == 0 && i != 0) buf.write(' ');
  }
  return buf.toString().split('').reversed.join();
}
