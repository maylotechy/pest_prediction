import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import 'history_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ApiService _apiService = ApiService();
  
  // State variables mapping strictly to the backend schema
  final _formKey = GlobalKey<FormState>();
  double? temp;
  double? humidity;
  double? rainfall;
  String? soilCondition = 'Moist'; 
  String? pestPresence = 'No';     

  bool _isLoadingPrediction = false;
  Map<String, dynamic>? _predictionResult;

  // Batch states
  bool _isLoadingCsv = false;
  List<dynamic>? _csvResults;
  
  final List<String> soilConditions = ['Dry', 'Moist', 'Wet'];
  final List<String> pestSeverities = ['Yes', 'No'];

  /// Communicates with backend and locally caches the successful prediction data.
  Future<void> _submitManualPrediction() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      
      setState(() {
        _isLoadingPrediction = true;
        _predictionResult = null;
      });

      try {
        final result = await _apiService.predict({
          'Temperature_C': temp,
          'Humidity_%': humidity,
          'Rainfall_mm': rainfall,
          'Soil_Condition': soilCondition,
          'Pest_Presence': pestPresence,
        });

        setState(() {
          _predictionResult = result;
        });

        // Background History Save
        _saveToHistory(result);

      } catch (e) {
        if(mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('API Error: ${e.toString()}'), backgroundColor: Colors.red.shade400),
           );
        }
      } finally {
        setState(() {
          _isLoadingPrediction = false;
        });
      }
    }
  }

  /// Appends the latest prediction object directly into SharedPreferences local storage.
  Future<void> _saveToHistory(Map<String, dynamic> result) async {
    final prefs = await SharedPreferences.getInstance();
    
    final historyEntry = {
      'date': DateFormat('MMM dd, yyyy - hh:mm a').format(DateTime.now()),
      'temp': temp,
      'hum': humidity,
      'rain': rainfall,
      'soil': soilCondition,
      'pest': pestPresence,
      'prediction': result['prediction'],
      'recommendation': result['recommendation'],
    };

    List<String> historyStrList = prefs.getStringList('prediction_history') ?? [];
    historyStrList.add(jsonEncode(historyEntry));
    await prefs.setStringList('prediction_history', historyStrList);
  }

  Future<void> _uploadCsv() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (result != null) {
        setState(() {
          _isLoadingCsv = true;
          _csvResults = null;
        });

        final responses = await _apiService.uploadCsv(result.files.first);

        setState(() {
          _csvResults = responses;
        });
      }
    } catch (e) {
       if(mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Upload Error: ${e.toString()}'), backgroundColor: Colors.red.shade400),
           );
       }
    } finally {
      setState(() {
        _isLoadingCsv = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AI Risk Predictor', style: TextStyle(fontWeight: FontWeight.w900)),
          bottom: TabBar(
            indicatorColor: const Color(0xFF50C878),
            labelColor: const Color(0xFF50C878),
            unselectedLabelColor: Colors.grey.shade500,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            tabs: const [
              Tab(icon: Icon(Icons.display_settings_rounded), text: 'Manual'),
              Tab(icon: Icon(Icons.document_scanner_rounded), text: 'Batch (CSV)'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const HistoryPage()),
            );
          },
          backgroundColor: const Color(0xFF50C878),
          icon: const Icon(Icons.history_rounded, color: Colors.white),
          label: const Text('History', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: TabBarView(
          children: [
            _buildManualInputTab(),
            _buildCsvUploadTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildManualInputTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 20.0),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // Glassmorphic Pastel Form Container
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF50C878).withOpacity(0.08),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    _buildTextField(
                      label: 'Temperature (°C)',
                      icon: Icons.thermostat_rounded,
                      onSaved: (val) => temp = double.tryParse(val!),
                    ),
                    const SizedBox(height: 20),
                    _buildTextField(
                      label: 'Humidity (%)',
                      icon: Icons.water_drop_rounded,
                      onSaved: (val) => humidity = double.tryParse(val!),
                    ),
                    const SizedBox(height: 20),
                    _buildTextField(
                      label: 'Rainfall (mm)',
                      icon: Icons.cloud_rounded,
                      onSaved: (val) => rainfall = double.tryParse(val!),
                    ),
                    const SizedBox(height: 24),
                    DropdownButtonFormField<String>(
                      value: soilCondition,
                      decoration: _buildInputDecoration('Soil Condition', Icons.terrain_rounded),
                      items: soilConditions.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                      onChanged: (val) => setState(() => soilCondition = val),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      value: pestPresence,
                      decoration: _buildInputDecoration('Current Pest Presence', Icons.pest_control_rounded),
                      items: pestSeverities.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                      onChanged: (val) => setState(() => pestPresence = val),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isLoadingPrediction ? null : _submitManualPrediction,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF50C878),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                elevation: 10,
                shadowColor: const Color(0xFF50C878).withOpacity(0.4),
                minimumSize: const Size(double.infinity, 60),
              ),
              child: _isLoadingPrediction 
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) 
                  : const Text('Generate Prediction', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
            const SizedBox(height: 32),
            if (_predictionResult != null) _buildResultCard(),
            const SizedBox(height: 80), // Padding for FA Button
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({required String label, required IconData icon, required void Function(String?) onSaved}) {
    return TextFormField(
      decoration: _buildInputDecoration(label, icon),
      keyboardType: TextInputType.number,
      validator: (value) => value == null || value.isEmpty ? 'Field required' : null,
      onSaved: onSaved,
    );
  }

  InputDecoration _buildInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
      prefixIcon: Icon(icon, color: const Color(0xFF50C878)),
      filled: true,
      fillColor: const Color(0xFFF1F8F4),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF50C878), width: 2)),
    );
  }

  Widget _buildResultCard() {
    final riskLevel = _predictionResult!['prediction']?.toString().toUpperCase() ?? 'UNKNOWN';
    final recommendation = _predictionResult!['recommendation']?.toString() ?? '';

    Color cardColor = const Color(0xFF50C878); 
    IconData riskIcon = Icons.eco_rounded;

    if (riskLevel.contains('HIGH')) {
      cardColor = const Color(0xFFE57373);
      riskIcon = Icons.warning_rounded;
    } else if (riskLevel.contains('MODERATE')) {
      cardColor = const Color(0xFFFFB74D);
      riskIcon = Icons.notifications_active_rounded;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32.0),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: cardColor.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(riskIcon, color: Colors.white, size: 60),
          const SizedBox(height: 16),
          Text(
            'RISK: $riskLevel',
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              recommendation,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.white, height: 1.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCsvUploadTab() {
     return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: const Color(0xFF50C878).withOpacity(0.08), blurRadius: 30, offset: const Offset(0, 10))],
              ),
              child: Column(
                children: [
                  const Icon(Icons.data_exploration_rounded, size: 60, color: Color(0xFF8CD7A3)),
                  const SizedBox(height: 16),
                  const Text('Batch Analytics', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF2E4F39))),
                  const SizedBox(height: 8),
                  const Text('Upload a CSV containing your sensor arrays to rapidly infer crop risk distributions.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    icon: _isLoadingCsv 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)) 
                        : const Icon(Icons.cloud_upload_rounded),
                    label: Text(_isLoadingCsv ? 'Analyzing...' : 'Upload CSV'),
                    onPressed: _isLoadingCsv ? null : _uploadCsv,
                    style: ElevatedButton.styleFrom(
                       backgroundColor: const Color(0xFF2E4F39),
                       foregroundColor: Colors.white,
                       padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 32),
                       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                       textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              )
            ),
          const SizedBox(height: 24),
          
          if (_csvResults != null)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor: MaterialStateProperty.resolveWith((states) => const Color(0xFFF1F8F4)),
                      headingTextStyle: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF2E4F39)),
                      columns: _buildDataColumns(),
                      rows: _buildDataRows(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<DataColumn> _buildDataColumns() {
    if (_csvResults == null || _csvResults!.isEmpty) return [];
    
    final keys = (_csvResults!.first as Map<String, dynamic>).keys.toList();
    
    return keys.map((k) => DataColumn(
      label: Text(k.replaceAll('_', ' ').toUpperCase())
    )).toList();
  }

  List<DataRow> _buildDataRows() {
    if (_csvResults == null) return [];
    
    final keys = (_csvResults!.first as Map<String, dynamic>).keys.toList();
    
    return _csvResults!.map((row) {
      final rowMap = row as Map<String, dynamic>;
      
      final risk = rowMap['predicted_risk']?.toString().toUpperCase() ?? '';
      Color? rowColor;
      if (risk.contains('HIGH')) rowColor = Colors.red.shade50;
      else if (risk.contains('MODERATE')) rowColor = Colors.amber.shade50;
      else if (risk.contains('LOW')) rowColor = Colors.green.shade50;

      return DataRow(
        color: rowColor != null ? MaterialStateProperty.all(rowColor) : null,
        cells: keys.map((k) => DataCell(Text(rowMap[k]?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)))).toList(),
      );
    }).toList();
  }
}
