import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ApiService _apiService = ApiService();
  bool _isManualInput = true; // true for Input Details, false for Upload File
  
  // State variables mapping strictly to the backend schema
  final _formKey = GlobalKey<FormState>();
  double? temp;
  double? humidity;
  double? rainfall;
  String? soilCondition; 
  String? pestPresence;     

  bool _isLoadingPrediction = false;
  Map<String, dynamic>? _predictionResult;

  // Batch states
  bool _isLoadingCsv = false;
  List<dynamic>? _csvResults;
  String? _selectedFileName;
  
  final List<String> soilConditions = ['Dry', 'Moist', 'Wet'];
  final List<String> pestSeverities = ['Yes', 'No'];

  Future<void> _submitManualPrediction() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      
      setState(() {
        _isLoadingPrediction = true;
        _predictionResult = null;
      });

      try {
        final isAlive = await _apiService.checkServerHealth();
        if (!isAlive) {
          if (mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
               const SnackBar(content: Text('Server is not running'), backgroundColor: Colors.red),
             );
          }
          return;
        }

        final result = await _apiService.predict({
          'Temperature_C': temp,
          'Humidity_%': humidity,
          'Rainfall_mm': rainfall,
          'Soil_Condition': soilCondition ?? 'Moist',
          'Pest_Presence': pestPresence ?? 'No',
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
          _selectedFileName = result.files.first.name;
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
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550), // Cap width for responsive tablet/desktop display
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              const SizedBox(height: 20),
              // Main Title
              const Center(
                child: Text(
                  'Pest Outbreak Prediction',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Circular Logo Mock
              Center(
                child: _buildLogo(),
              ),
              const SizedBox(height: 16),
              // Orange Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                color: const Color(0xFFE8833A), // The distinct orange from the image
                child: Text(
                  _isManualInput ? 'INPUT DETAILS' : 'UPLOAD FILE',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              // Content Area
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: _isManualInput ? _buildManualInputForm() : _buildCsvUploadView(),
              ),
              // Navigation / Action Buttons at the bottom
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
                child: _buildBottomActions(),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 80,
      height: 80,
      decoration: const BoxDecoration(
        color: Color(0xFF388E3C), // Deep green
        shape: BoxShape.circle,
      ),
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.public, color: Color(0xFF1E5D2A), size: 60), // Globe pseudo-texture
          Icon(Icons.eco, color: Colors.lightGreenAccent, size: 40),
        ],
      ),
    );
  }

  Widget _buildManualInputForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade400, width: 1.5),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            _buildCustomField(
              label: 'Temperature (°C)',
              icon: Icons.thermostat,
              validator: (val) {
                if (val == null || val.isEmpty) return 'Required';
                final numVal = double.tryParse(val);
                if (numVal == null) return 'Invalid number format';
                if (numVal < -50 || numVal > 60) return 'Valid range is -50 to 60';
                return null;
              },
              onSaved: (val) => temp = double.tryParse(val!),
            ),
            _buildCustomField(
              label: 'Humidity (%)',
              icon: Icons.water_drop_outlined,
              validator: (val) {
                if (val == null || val.isEmpty) return 'Required';
                final numVal = double.tryParse(val);
                if (numVal == null) return 'Invalid number format';
                if (numVal < 0 || numVal > 100) return 'Valid range is 0 to 100';
                return null;
              },
              onSaved: (val) => humidity = double.tryParse(val!),
            ),
            _buildCustomDropdown(
              label: 'Soil conditions',
              icon: Icons.grass_outlined,
              items: soilConditions,
              value: soilCondition,
              onChanged: (val) => setState(() => soilCondition = val),
            ),
            _buildCustomDropdown(
              label: 'Historical pest data',
              icon: Icons.trending_up, // Icon from screenshot
              items: pestSeverities,
              value: pestPresence,
              onChanged: (val) => setState(() => pestPresence = val),
            ),
            _buildCustomField(
              label: 'Rainfall (mm)',
              icon: Icons.cloud_outlined,
              validator: (val) {
                if (val == null || val.isEmpty) return 'Required';
                final numVal = double.tryParse(val);
                if (numVal == null) return 'Invalid number format';
                if (numVal < 0 || numVal > 5000) return 'Valid range is 0 to 5000';
                return null;
              },
              onSaved: (val) => rainfall = double.tryParse(val!),
            ),
            if (_predictionResult != null) ...[
              const SizedBox(height: 16),
              _buildResultCard(),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildCustomField({required String label, required IconData icon, required void Function(String?) onSaved, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF2B5C9C), size: 20), // Blue Icon
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87),
              ),
            ],
          ),
          const SizedBox(height: 4),
          TextFormField(
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE8833A), width: 1.0), // Orange border
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE8833A), width: 2.0),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 1.0),
              ),
            ),
            validator: validator ?? (value) => value == null || value.isEmpty ? 'Required' : null,
            onSaved: onSaved,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomDropdown({required String label, required IconData icon, required List<String> items, required String? value, required void Function(String?) onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF2B5C9C), size: 20), // Blue Icon
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87),
              ),
            ],
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: value,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE8833A), width: 1.0),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE8833A), width: 2.0),
              ),
            ),
            items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 14)))).toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildCsvUploadView() {
    return Container(
      constraints: const BoxConstraints(minHeight: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Mimicking the file picker list view in the screenshot
          ListTile(
            leading: const Icon(Icons.folder_open, color: Color(0xFF2B5C9C)),
            title: const Text('Choose a file', style: TextStyle(fontWeight: FontWeight.w600)),
            onTap: _isLoadingCsv ? null : _uploadCsv,
          ),
          const Divider(),
          if (_selectedFileName != null)
             ListTile(
              leading: const Icon(Icons.table_chart, color: Color(0xFF2B5C9C)),
              title: Text(_selectedFileName!, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          if (_isLoadingCsv)
            const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()),
          
          if (_csvResults != null) ... [
             const Divider(),
             const Text('Batch Results Received!', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
             SizedBox(
               height: 200,
               child: SingleChildScrollView(
                 scrollDirection: Axis.vertical,
                 child: SingleChildScrollView(
                   scrollDirection: Axis.horizontal,
                   child: DataTable(
                      headingRowColor: MaterialStateProperty.resolveWith((states) => Colors.grey.shade100),
                      columns: _buildDataColumns(),
                      rows: _buildDataRows(),
                    ),
                 ),
               ),
             )
          ]
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    if (_isManualInput) {
      // Screen 1: Row of two buttons (Predict and Upload File)
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoadingPrediction ? null : _submitManualPrediction,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2962FF), // Vivid blue
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: _isLoadingPrediction 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('PREDICT', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: () => setState(() => _isManualInput = false),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2962FF), 
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Upload File', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      );
    } else {
      // Screen 2: Row of two buttons
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoadingCsv ? null : _uploadCsv,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2962FF), 
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Upload File', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: () => setState(() => _isManualInput = true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2962FF), 
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Input Data', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          )
        ],
      );
    }
  }

  Widget _buildResultCard() {
    final riskLevel = _predictionResult!['prediction']?.toString().toUpperCase() ?? 'UNKNOWN';
    final recommendation = _predictionResult!['recommendation']?.toString() ?? '';

    Color cardColor = Colors.green.shade400; 
    if (riskLevel.contains('HIGH')) cardColor = Colors.red.shade500;
    else if (riskLevel.contains('MODERATE')) cardColor = Colors.amber.shade500;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text('RISK LEVEL: $riskLevel', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
          const SizedBox(height: 8),
          Text(recommendation, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }

  List<DataColumn> _buildDataColumns() {
    if (_csvResults == null || _csvResults!.isEmpty) return [];
    final keys = (_csvResults!.first as Map<String, dynamic>).keys.toList();
    return keys.map((k) => DataColumn(label: Text(k.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontSize: 12)))).toList();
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
        cells: keys.map((k) => DataCell(Text(rowMap[k]?.toString() ?? '', style: const TextStyle(fontSize: 12)))).toList(),
      );
    }).toList();
  }
}
