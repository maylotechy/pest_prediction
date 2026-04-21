import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  
  // --- Manual Input State ---
  final _formKey = GlobalKey<FormState>();
  double? temp;
  double? humidity;
  double? rainfall;
  String? soilCondition = 'Normal';
  String? pestPresence = 'Low';

  bool _isLoadingPrediction = false;
  Map<String, dynamic>? _predictionResult;

  // --- CSV Upload State ---
  bool _isLoadingCsv = false;
  List<dynamic>? _csvResults;
  
  // Example dummy lists for dropdowns
  final List<String> soilConditions = ['Normal', 'Dry', 'Waterlogged', 'Nutrient Deficient'];
  final List<String> pestSeverities = ['None', 'Low', 'Moderate', 'High'];

  Future<void> _submitManualPrediction() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      
      setState(() {
        _isLoadingPrediction = true;
        _predictionResult = null;
      });

      try {
        final result = await _apiService.predict({
          'Temp': temp,
          'Humidity': humidity,
          'Rainfall': rainfall,
          'Soil Condition': soilCondition,
          'Pest Presence': pestPresence,
        });

        setState(() {
          _predictionResult = result;
        });
      } catch (e) {
        if(mounted) {
           String errorMsg = e.toString();
           if (errorMsg.startsWith('Exception: ')) {
             errorMsg = errorMsg.replaceAll('Exception: ', '');
           }
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text(errorMsg), backgroundColor: Colors.red),
           );
        }
      } finally {
        setState(() {
          _isLoadingPrediction = false;
        });
      }
    }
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
           String errorMsg = e.toString();
           if (errorMsg.startsWith('Exception: ')) {
             errorMsg = errorMsg.replaceAll('Exception: ', '');
           }
           if (errorMsg.contains('Missing required feature column') || errorMsg.contains('Error processing CSV')) {
             errorMsg = 'Invalid CSV format. Please ensure all required columns are present and data is valid.';
           }
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text(errorMsg), backgroundColor: Colors.red),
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
          title: const Text('Pest Risk Prediction System'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.edit_note), text: 'Manual Input'),
              Tab(icon: Icon(Icons.upload_file), text: 'Batch Upload (CSV)'),
            ],
          ),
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
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
             Text(
              'Enter Environmental Data',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Temperature (°C)', prefixIcon: Icon(Icons.thermostat)),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Required';
                        final numVal = double.tryParse(value);
                        if (numVal == null) return 'Invalid number format';
                        if (numVal < -50 || numVal > 60) return 'Valid range is -50 to 60';
                        return null;
                      },
                      onSaved: (value) => temp = double.tryParse(value!),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Humidity (%)', prefixIcon: Icon(Icons.water_drop)),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Required';
                        final numVal = double.tryParse(value);
                        if (numVal == null) return 'Invalid number format';
                        if (numVal < 0 || numVal > 100) return 'Valid range is 0 to 100';
                        return null;
                      },
                      onSaved: (value) => humidity = double.tryParse(value!),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Rainfall (mm)', prefixIcon: Icon(Icons.cloud)),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Required';
                        final numVal = double.tryParse(value);
                        if (numVal == null) return 'Invalid number format';
                        if (numVal < 0 || numVal > 5000) return 'Valid range is 0 to 5000';
                        return null;
                      },
                      onSaved: (value) => rainfall = double.tryParse(value!),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: soilCondition,
                      decoration: const InputDecoration(labelText: 'Soil Condition', prefixIcon: Icon(Icons.terrain)),
                      items: soilConditions.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (val) => setState(() => soilCondition = val),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: pestPresence,
                      decoration: const InputDecoration(labelText: 'Current Pest Presence', prefixIcon: Icon(Icons.pest_control)),
                      items: pestSeverities.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (val) => setState(() => pestPresence = val),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: _isLoadingPrediction ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.analytics),
              label: Text(_isLoadingPrediction ? 'Predicting...' : 'Predict Risk'),
              onPressed: _isLoadingPrediction ? null : _submitManualPrediction,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 18),
              ),
            ),
            const SizedBox(height: 32),
            if (_predictionResult != null) _buildResultCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard() {
    final riskLevel = _predictionResult!['risk_level']?.toString().toUpperCase() ?? 'UNKNOWN';
    final recommendation = _predictionResult!['recommendation']?.toString() ?? 'No recommendation provided.';

    Color cardColor = Colors.green.shade100;
    Color textColor = Colors.green.shade900;
    IconData riskIcon = Icons.check_circle;

    if (riskLevel.contains('HIGH')) {
      cardColor = Colors.red.shade100;
      textColor = Colors.red.shade900;
      riskIcon = Icons.warning_amber_rounded;
    } else if (riskLevel.contains('MODERATE')) {
      cardColor = Colors.orange.shade100;
      textColor = Colors.orange.shade900;
      riskIcon = Icons.info_outline;
    }

    return Card(
      color: cardColor,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(riskIcon, color: textColor, size: 32),
                const SizedBox(width: 12),
                Text(
                  'Risk Level: $riskLevel',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textColor),
                ),
              ],
            ),
            const Divider(height: 32),
            Text(
              'Management Recommendation',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
            ),
            const SizedBox(height: 8),
            Text(
              recommendation,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: textColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvUploadTab() {
     return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
           Text(
            'Upload Historical or Sensor Data (CSV)',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: _isLoadingCsv 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) 
                : const Icon(Icons.file_upload),
            label: Text(_isLoadingCsv ? 'Processing...' : 'Select CSV File'),
            onPressed: _isLoadingCsv ? null : _uploadCsv,
             style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              ),
          ),
          const SizedBox(height: 24),
          if (_csvResults != null)
            Expanded(
              child: Card(
                elevation: 2,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor: MaterialStateProperty.resolveWith((states) => Theme.of(context).colorScheme.primaryContainer),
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
    
    // Extract keys from the first row
    final keys = (_csvResults!.first as Map<String, dynamic>).keys.toList();
    
    // Sort keys so that 'predicted_risk' and 'recommendation' are at the end ideally,
    // For simplicity, just use the keys as they appear.
    return keys.map((k) => DataColumn(
      label: Text(
        k.replaceAll('_', ' ').toUpperCase(),
        style: const TextStyle(fontWeight: FontWeight.bold),
      )
    )).toList();
  }

  List<DataRow> _buildDataRows() {
    if (_csvResults == null) return [];
    
    final keys = (_csvResults!.first as Map<String, dynamic>).keys.toList();
    
    return _csvResults!.map((row) {
      final rowMap = row as Map<String, dynamic>;
      
      // Check risk to color code the row lightly
      final risk = rowMap['predicted_risk']?.toString().toUpperCase() ?? '';
      Color? rowColor;
      if (risk.contains('HIGH')) rowColor = Colors.red.shade50;
      else if (risk.contains('MODERATE')) rowColor = Colors.orange.shade50;
      else if (risk.contains('LOW')) rowColor = Colors.green.shade50;

      return DataRow(
        color: rowColor != null ? MaterialStateProperty.all(rowColor) : null,
        cells: keys.map((k) => DataCell(Text(rowMap[k]?.toString() ?? ''))).toList(),
      );
    }).toList();
  }
}
