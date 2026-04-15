import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Map<String, dynamic>> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? historyStr = prefs.getStringList('prediction_history');
    
    if (historyStr != null) {
      setState(() {
        _history = historyStr.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
      });
    }
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('prediction_history');
    setState(() {
      _history = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F8F4),
      appBar: AppBar(
        title: const Text('Prediction History', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF2E4F39),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: _history.isEmpty ? null : () => _clearHistory(),
            tooltip: 'Clear History',
          )
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF50C878)))
        : _history.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history_rounded, size: 80, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text('No previous predictions found.', style: TextStyle(color: Colors.grey.shade500, fontSize: 16)),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: _history.length,
                itemBuilder: (context, index) {
                  // Display newest predictions at the top
                  final item = _history[_history.length - 1 - index];
                  return _buildHistoryCard(item);
                },
              ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> item) {
    final risk = item['prediction']?.toString().toUpperCase() ?? 'UNKNOWN';
    Color riskColor = Colors.green.shade500;
    if (risk.contains('HIGH')) riskColor = Colors.red.shade500;
    else if (risk.contains('MODERATE')) riskColor = Colors.orange.shade500;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF50C878).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text(
                   item['date'] ?? 'Unknown Date', 
                   style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.bold),
                 ),
                 Container(
                   padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                   decoration: BoxDecoration(
                     color: riskColor.withOpacity(0.12),
                     borderRadius: BorderRadius.circular(20),
                   ),
                   child: Text(
                     risk,
                     style: TextStyle(color: riskColor, fontWeight: FontWeight.w900, fontSize: 12),
                   ),
                 )
               ],
             ),
             const SizedBox(height: 20),
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 _buildMetric(Icons.thermostat, '${item['temp']}°C'),
                 _buildMetric(Icons.water_drop, '${item['hum']}%'),
                 _buildMetric(Icons.cloud, '${item['rain']}mm'),
               ],
             ),
             const SizedBox(height: 16),
             Row(
               mainAxisAlignment: MainAxisAlignment.start,
               children: [
                 _buildMetric(Icons.terrain_rounded, 'Soil: ${item['soil']}'),
                 const SizedBox(width: 24),
                 _buildMetric(Icons.pest_control, 'Pest: ${item['pest']}'),
               ],
             )
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF50C878)),
        const SizedBox(width: 6),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2E4F39))),
      ],
    );
  }
}
