import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'home_page.dart';

class IntroPage extends StatefulWidget {
  const IntroPage({super.key});

  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> {
  final ApiService _apiService = ApiService();
  bool _isCheckingServer = false;

  /// Validates backend connectivity before routing user into the dashboard.
  Future<void> _handleGetStarted() async {
    setState(() {
      _isCheckingServer = true;
    });

    final isAlive = await _apiService.checkServerHealth();

    setState(() {
      _isCheckingServer = false;
    });

    if (isAlive) {
      if (mounted) {
        Navigator.pushReplacement(
          context, 
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.wifi_off_rounded, color: Colors.white),
                SizedBox(width: 12),
                Expanded(child: Text('Backend Unreachable! Please verify the Python server is running.')),
              ],
            ),
            backgroundColor: Color(0xFFE57373),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550), // Responsive clamp
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
              const Spacer(),
              // A pseudo 3D icon using layered glass/shadows matching the orange theme
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE8833A).withOpacity(0.25), // Orange shadow
                      blurRadius: 40,
                      offset: const Offset(0, 25),
                    ),
                    BoxShadow(
                      color: Colors.white.withOpacity(0.9),
                      blurRadius: 20,
                      offset: const Offset(-10, -10),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.public, // Matches the globe icon aesthetic from home page
                    size: 80,
                    color: Color(0xFFE8833A), // Orange icon
                  ),
                ),
              ),
              const SizedBox(height: 60),
              Text(
                'Protect Your Crops',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: Colors.black87,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'AI-driven pest risk forecasting designed for modern agricultural sustainability.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: _isCheckingServer ? null : _handleGetStarted,
                style: ElevatedButton.styleFrom(
                   backgroundColor: const Color(0xFF2962FF), // Vivid blue to match "PREDICT" button
                   foregroundColor: Colors.white,
                   padding: const EdgeInsets.symmetric(vertical: 20),
                   minimumSize: const Size(double.infinity, 60),
                   shape: RoundedRectangleBorder(
                     borderRadius: BorderRadius.circular(20),
                   ),
                   elevation: 10,
                   shadowColor: const Color(0xFF2962FF).withOpacity(0.4),
                ),
                child: _isCheckingServer
                  ? const SizedBox(
                      width: 24, 
                      height: 24, 
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Get Started', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 22)
                      ],
                    ),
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
}
