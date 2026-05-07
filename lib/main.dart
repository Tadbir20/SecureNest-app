import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FirebaseAuth.instance.signInAnonymously();
  runApp(const SmartHomeApp());
}

class SmartHomeApp extends StatelessWidget {
  const SmartHomeApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.deepPurple, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // FIXED REGION URL IS HERE!
  final DatabaseReference _db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: 'https://nest-a6ae1-default-rtdb.asia-southeast1.firebasedatabase.app'
  ).ref();

  String doorStatus = "Loading...";
  bool gasAlert = false;
  bool intruderAlert = false;
  String currentPassword = "";
  String securityAnswer = "";

  @override
  void initState() {
    super.initState();
    _listenToDatabase();
  }

  void _listenToDatabase() {
    _db.onValue.listen((event) {
      if (event.snapshot.value != null) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        setState(() {
          doorStatus = data['doorStatus']?.toString() ?? "Unknown";
          gasAlert = data['gasAlert'] ?? false;
          intruderAlert = data['intruderAlert'] ?? false;
          currentPassword = data['systemPassword']?.toString() ?? "1234";
          securityAnswer = data['securityAnswer']?.toString().toLowerCase() ?? "George";
        });
      }
    });
  }

  void _toggleDoor() {
    String nextStatus = (doorStatus == "Locked") ? "Unlocked" : "Locked";
    _db.update({"doorStatus": nextStatus});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Secure Nest Dashboard"),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildStatusCard(
              "Door Status",
              doorStatus,
              doorStatus == "Locked" ? Icons.lock : Icons.lock_open,
              doorStatus == "Locked" ? Colors.red : Colors.green,
              onTap: _toggleDoor,
            ),

            const SizedBox(height: 15),
            if (gasAlert) _buildAlertCard("GAS/FIRE DETECTED", Icons.local_fire_department, Colors.orange),
            if (intruderAlert) _buildAlertCard("PERSON AT DOOR", Icons.directions_run, Colors.blue),

            const SizedBox(height: 40),

            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
              onPressed: () => _showChangePasswordDialog(context),
              icon: const Icon(Icons.password),
              label: const Text("Change Door Password"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(String title, String val, IconData icon, Color color, {VoidCallback? onTap}) {
    return Card(
      elevation: 4,
      child: ListTile(
        leading: Icon(icon, color: color, size: 40),
        title: Text(title),
        subtitle: Text(val, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 18)),
        trailing: const Icon(Icons.touch_app),
        onTap: onTap,
      ),
    );
  }

  Widget _buildAlertCard(String title, IconData icon, Color color) {
    return Card(
      color: color.withOpacity(0.1),
      shape: RoundedRectangleBorder(side: BorderSide(color: color), borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ),
    );
  }

  // --- FULL OTP & PASSWORD LOGIC ---

  void _showChangePasswordDialog(BuildContext context) {
    TextEditingController oldPassCtrl = TextEditingController();
    TextEditingController newPassCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Change Password"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldPassCtrl, decoration: const InputDecoration(labelText: "Old Password")),
            TextField(controller: newPassCtrl, decoration: const InputDecoration(labelText: "New Password")),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                _showForgotPassDialog(context); // Triggers the OTP flow
              },
              child: const Text("Forgot Password?")
          ),
          ElevatedButton(
              onPressed: () {
                if (oldPassCtrl.text == currentPassword) {
                  _db.update({"systemPassword": newPassCtrl.text});
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Password Updated!")));
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Wrong Old Password")));
                }
              },
              child: const Text("Update")
          ),
        ],
      ),
    );
  }

  void _showForgotPassDialog(BuildContext context) {
    TextEditingController answerCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Security Question"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("What is your pet's name?"),
            TextField(controller: answerCtrl, decoration: const InputDecoration(labelText: "Answer to get the otp")),
          ],
        ),
        actions: [
          ElevatedButton(
              onPressed: () {
                if (answerCtrl.text.toLowerCase().trim() == securityAnswer) {
                  Navigator.pop(context);
                  _generateAndShowOTP(context);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Wrong Answer")));
                }
              },
              child: const Text("Submit")
          ),
        ],
      ),
    );
  }

  void _generateAndShowOTP(BuildContext context) {
    // Generate 4 digit OTP
    String generatedOTP = (Random().nextInt(9000) + 1000).toString();

    showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("New Message (Simulation)"),
          content: Text("Your Smart Home OTP is: $generatedOTP"),
          actions: [
            ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _showResetWithOTPDialog(context, generatedOTP);
                },
                child: const Text("Close")
            )
          ],
        )
    );
  }

  void _showResetWithOTPDialog(BuildContext context, String validOTP) {
    TextEditingController otpCtrl = TextEditingController();
    TextEditingController newPassCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Reset Password"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: otpCtrl, decoration: const InputDecoration(labelText: "Enter OTP")),
            TextField(controller: newPassCtrl, decoration: const InputDecoration(labelText: "Enter New Password")),
          ],
        ),
        actions: [
          ElevatedButton(
              onPressed: () {
                if (otpCtrl.text == validOTP) {
                  _db.update({"systemPassword": newPassCtrl.text});
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Password Reset Successful!")));
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Invalid OTP")));
                }
              },
              child: const Text("Confirm Reset")
          ),
        ],
      ),
    );
  }
}