import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'dart:async';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:qr_code_scanner/qr_code_scanner.dart' as scanner;
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server/gmail.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

import 'VideoCall.dart';

class DoctorAppointmentsPage extends StatefulWidget {
  @override
  _DoctorAppointmentsPageState createState() => _DoctorAppointmentsPageState();
}

class _DoctorAppointmentsPageState extends State<DoctorAppointmentsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  bool isLoading = true;
  String? doctorId;
  String? doctorName;


  List<Map<String, dynamic>> todayAppointments = [];
  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> pastAppointments = [];
  List<Map<String, dynamic>> cancelledAppointments = [];

  List<Map<String, dynamic>> filteredTodayAppointments = [];
  List<Map<String, dynamic>> filteredUpcomingAppointments = [];
  List<Map<String, dynamic>> filteredPastAppointments = [];
  List<Map<String, dynamic>> filteredCancelledAppointments = [];

  double totalEarnings = 0;
  double todayEarnings = 0;
  int totalPatients = 0;
  int completedAppointments = 0;

  int selectedTab = 0;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();

    _searchController.addListener(_onSearchChanged);
    _getCurrentDoctor();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _filterAppointments();
    });
  }

  void _filterAppointments() {
    if (_searchQuery.isEmpty) {
      filteredTodayAppointments = List.from(todayAppointments);
      filteredUpcomingAppointments = List.from(upcomingAppointments);
      filteredPastAppointments = List.from(pastAppointments);
      filteredCancelledAppointments = List.from(cancelledAppointments);
    } else {
      filteredTodayAppointments = todayAppointments.where((app) =>
          _matchesSearch(app)).toList();
      filteredUpcomingAppointments = upcomingAppointments.where((app) =>
          _matchesSearch(app)).toList();
      filteredPastAppointments = pastAppointments.where((app) =>
          _matchesSearch(app)).toList();
      filteredCancelledAppointments = cancelledAppointments.where((app) =>
          _matchesSearch(app)).toList();
    }
  }

  bool _matchesSearch(Map<String, dynamic> appointment) {
    final patientName = (appointment['patientName'] ?? '').toLowerCase();
    final patientId = (appointment['patientId'] ?? '').toLowerCase();
    final bookingId = (appointment['appointmentId'] ?? '').toLowerCase();
    final slotTime = '${appointment['slotStart']} ${appointment['slotEnd']}'.toLowerCase();

    return patientName.contains(_searchQuery) ||
        patientId.contains(_searchQuery) ||
        bookingId.contains(_searchQuery) ||
        slotTime.contains(_searchQuery);
  }

  Future<void> _getCurrentDoctor() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        doctorId = user.uid;
      });

      await _fetchDoctorName();
      await _fetchAppointments();
    }
  }

  Future<void> _fetchDoctorName() async {
    try {
      DatabaseEvent event = await _database.child('doctor').child(doctorId!).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> doctorData = snapshot.value as Map<dynamic, dynamic>;
        setState(() {
          doctorName = doctorData['name'] ?? 'Doctor';
        });
      }
    } catch (e) {
      print("Error fetching doctor name: $e");
    }
  }

  Future<void> _fetchAppointments() async {
    setState(() {
      isLoading = true;
    });

    try {
      DatabaseEvent event = await _database.child('appointments').once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> appointmentsMap = snapshot.value as Map<dynamic, dynamic>;

        List<Map<String, dynamic>> allAppointments = [];
        double total = 0;
        int completed = 0;

        appointmentsMap.forEach((key, value) {
          Map<String, dynamic> appointment = Map<String, dynamic>.from(value);

          if (appointment['doctorId'] == doctorId) {
            appointment['appointmentId'] = key;
            allAppointments.add(appointment);

            if (appointment['status'] == 'confirmed' || appointment['status'] == 'completed') {
              double fee = double.tryParse(appointment['fees']?.toString() ?? '0') ?? 0;
              total += fee;
              completed++;
            }
          }
        });

        allAppointments.sort((a, b) {
          DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
          DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        });

        DateTime now = DateTime.now();
        String todayStr = DateFormat('yyyy-MM-dd').format(now);

        setState(() {
          todayAppointments = allAppointments.where((app) {
            return (app['status'] == 'confirmed' || app['status'] == 'completed') &&
                (app['slotDate'] == todayStr ||
                    app['bookingTime']?.substring(0, 10) == todayStr);
          }).toList();

          upcomingAppointments = allAppointments.where((app) {
            return app['status'] == 'confirmed' && _isUpcoming(app);
          }).toList();

          pastAppointments = allAppointments.where((app) {
            return app['status'] == 'completed' ||
                (app['status'] == 'confirmed' && !_isUpcoming(app));
          }).toList();

          cancelledAppointments = allAppointments.where((app) {
            return app['status'] == 'cancelled';
          }).toList();

          filteredTodayAppointments = List.from(todayAppointments);
          filteredUpcomingAppointments = List.from(upcomingAppointments);
          filteredPastAppointments = List.from(pastAppointments);
          filteredCancelledAppointments = List.from(cancelledAppointments);

          totalEarnings = total;
          todayEarnings = todayAppointments.fold(0, (sum, app) {
            return sum + (double.tryParse(app['fees']?.toString() ?? '0') ?? 0);
          });
          totalPatients = allAppointments.length;
          completedAppointments = completed;
        });
      }
    } catch (e) {
      print("Error fetching appointments: $e");
      _showSnackBar('Error loading appointments', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  bool _isUpcoming(Map<String, dynamic> appointment) {
    try {
      String dateStr = appointment['slotDate'] ??
          appointment['bookingTime']?.substring(0, 10) ??
          DateTime.now().toIso8601String().substring(0, 10);

      DateTime appointmentDate = DateTime.parse(dateStr);
      DateTime today = DateTime.now();

      return appointmentDate.isAfter(today) ||
          (appointmentDate.year == today.year &&
              appointmentDate.month == today.month &&
              appointmentDate.day == today.day);
    } catch (e) {
      return true;
    }
  }

  Future<void> _updateAppointmentStatus(String appointmentId, String status) async {
    setState(() {
      isLoading = true;
    });

    try {
      await _database.child('appointments').child(appointmentId).update({
        'status': status,
        'updatedAt': DateTime.now().toIso8601String(),
      });

      DatabaseEvent event = await _database.child('appointments').child(appointmentId).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<String, dynamic> appointment = Map<String, dynamic>.from(snapshot.value as Map);
        String? patientId = appointment['patientId'];

        if (patientId != null) {
          await _database.child('patient_appointments').child(patientId).child(appointmentId).update({
            'status': status,
            'updatedAt': DateTime.now().toIso8601String(),
          });
        }
      }

      await _fetchAppointments();
      _showSnackBar('Appointment status updated', Colors.green);
    } catch (e) {
      print("Error updating status: $e");
      _showSnackBar('Error updating status', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  void _showStatusDialog(Map<String, dynamic> appointment) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('Update Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.check_circle_rounded, color: Colors.green),
                title: Text('Mark as Completed'),
                onTap: () {
                  Navigator.pop(context);
                  _updateAppointmentStatus(appointment['appointmentId'], 'completed');
                },
              ),
              ListTile(
                leading: Icon(Icons.cancel_rounded, color: Colors.red),
                title: Text('Cancel Appointment'),
                onTap: () {
                  Navigator.pop(context);
                  _updateAppointmentStatus(appointment['appointmentId'], 'cancelled');
                },
              ),
              ListTile(
                leading: Icon(Icons.access_time_rounded, color: Colors.orange),
                title: Text('Patient No-Show'),
                onTap: () {
                  Navigator.pop(context);
                  _updateAppointmentStatus(appointment['appointmentId'], 'no-show');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showInvoice(Map<String, dynamic> appointment) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Container(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.receipt_long_rounded, color: primaryBlue),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Payment Receipt',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20),

                _buildInvoiceRow('Booking ID', appointment['appointmentId']?.substring(0, 8) ?? 'N/A'),
                _buildInvoiceRow('Patient', appointment['patientName'] ?? 'N/A'),
                _buildInvoiceRow('Date', _formatDate(appointment['bookingTime'])),
                _buildInvoiceRow('Slot', '${appointment['slotStart']} - ${appointment['slotEnd']}'),
                _buildInvoiceRow('Payment Method', (appointment['paymentMethod'] ?? '').toUpperCase()),
                _buildInvoiceRow('Status', 'Paid', isHighlight: true),

                Divider(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Amount',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: darkText,
                      ),
                    ),
                    Text(
                      '₹${appointment['fees'] ?? '0'}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: primaryBlue,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    minimumSize: Size(double.infinity, 45),
                  ),
                  child: Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInvoiceRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
                color: isHighlight ? Colors.green : darkText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      if (dateStr.contains('T')) {
        DateTime date = DateTime.parse(dateStr);
        return DateFormat('dd MMM yyyy, hh:mm a').format(date);
      } else {
        return dateStr;
      }
    } catch (e) {
      return dateStr;
    }
  }

  String _getPatientInitials(String name) {
    if (name.isEmpty) return 'P';
    List<String> parts = name.split(' ');
    if (parts.length >= 2) {
      return parts[0][0] + parts[1][0];
    }
    return name[0];
  }

  void _navigateToVideoCall(Map<String, dynamic> appointment) {
    // Extract patient details from appointment
    Map<String, dynamic> patientDetails = {
      'patientId': appointment['patientId'] ?? '',
      'patientName': appointment['patientName'] ?? 'Patient',
      'patientEmail': appointment['patientEmail'] ?? '',
      'patientPhone': appointment['patientPhone'] ?? '',
    };

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DoctorVideoCallPage(
          appointment: appointment,
          doctorId: doctorId ?? '',
          doctorName: doctorName ?? 'Doctor',
          patientDetails: patientDetails, // Passing patient details correctly
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getCurrentList() {
    switch (selectedTab) {
      case 0: return filteredTodayAppointments;
      case 1: return filteredUpcomingAppointments;
      case 2: return filteredPastAppointments;
      case 3: return filteredCancelledAppointments;
      default: return [];
    }
  }

  int _getCurrentCount() {
    switch (selectedTab) {
      case 0: return filteredTodayAppointments.length;
      case 1: return filteredUpcomingAppointments.length;
      case 2: return filteredPastAppointments.length;
      case 3: return filteredCancelledAppointments.length;
      default: return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Appointments',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            if (doctorName != null)
              Text(
                'Dr. $doctorName',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        backgroundColor: primaryBlue,
        elevation: 0,
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
        ),
      )
          : Column(
        children: [
          Container(
            padding: EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        'Total Earnings',
                        '₹${totalEarnings.toStringAsFixed(0)}',
                        Icons.currency_rupee_rounded,
                        primaryBlue,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        "Today's Earnings",
                        '₹${todayEarnings.toStringAsFixed(0)}',
                        Icons.today_rounded,
                        Colors.green,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        'Total Patients',
                        totalPatients.toString(),
                        Icons.people_rounded,
                        Colors.orange,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        'Completed',
                        completedAppointments.toString(),
                        Icons.check_circle_rounded,
                        Colors.purple,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: _searchQuery.isNotEmpty ? primaryBlue : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by patient name, ID, booking ID...',
                  hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                  prefixIcon: Icon(Icons.search_rounded, color: primaryBlue, size: 22),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear_rounded, color: Colors.grey[500], size: 20),
                    onPressed: () => _searchController.clear(),
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                ),
                style: TextStyle(color: darkText, fontSize: 15),
              ),
            ),
          ),

          if (_searchQuery.isNotEmpty)
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'Found ${_getCurrentCount()} appointment${_getCurrentCount() != 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 13,
                      color: primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          Container(
            color: Colors.white,
            child: Row(
              children: [
                Expanded(child: _buildTab('Today', 0, filteredTodayAppointments.length)),
                Expanded(child: _buildTab('Upcoming', 1, filteredUpcomingAppointments.length)),
                Expanded(child: _buildTab('Past', 2, filteredPastAppointments.length)),
                Expanded(child: _buildTab('Cancelled', 3, filteredCancelledAppointments.length)),
              ],
            ),
          ),

          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: _buildAppointmentsList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String title, int index, int count) {
    bool isSelected = selectedTab == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedTab = index;
        });
      },
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? primaryBlue : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: isSelected ? primaryBlue : Colors.grey[600],
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                fontSize: 13,
              ),
            ),
            if (count > 0)
              Container(
                margin: EdgeInsets.only(top: 2),
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected ? primaryBlue : Colors.grey[400],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentsList() {
    List<Map<String, dynamic>> currentList = _getCurrentList();
    String emptyMessage;

    switch (selectedTab) {
      case 0:
        emptyMessage = _searchQuery.isNotEmpty
            ? 'No matching appointments today'
            : 'No appointments today';
        break;
      case 1:
        emptyMessage = _searchQuery.isNotEmpty
            ? 'No matching upcoming appointments'
            : 'No upcoming appointments';
        break;
      case 2:
        emptyMessage = _searchQuery.isNotEmpty
            ? 'No matching past appointments'
            : 'No past appointments';
        break;
      case 3:
        emptyMessage = _searchQuery.isNotEmpty
            ? 'No matching cancelled appointments'
            : 'No cancelled appointments';
        break;
      default:
        emptyMessage = '';
    }

    if (currentList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _searchQuery.isNotEmpty ? Icons.search_off_rounded : Icons.calendar_month_rounded,
              size: 80,
              color: Colors.grey[300],
            ),
            SizedBox(height: 16),
            Text(
              emptyMessage,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: darkText,
              ),
            ),
            if (_searchQuery.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Try different search terms',
                  style: TextStyle(color: Colors.grey[500]),
                ),
              ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(16),
      itemCount: currentList.length,
      itemBuilder: (context, index) {
        final appointment = currentList[index];
        return _buildAppointmentCard(appointment);
      },
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appointment) {
    bool isToday = selectedTab == 0;
    bool isUpcoming = selectedTab == 1;
    bool isPast = selectedTab == 2;
    bool isCancelled = selectedTab == 3;

    Color statusColor = isCancelled
        ? Colors.red
        : isPast
        ? Colors.grey
        : Colors.green;

    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryBlue.withOpacity(0.05), secondaryTeal.withOpacity(0.05)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: primaryBlue,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      _getPatientInitials(appointment['patientName'] ?? 'Patient'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment['patientName'] ?? 'Patient',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              appointment['status']?.toUpperCase() ?? 'CONFIRMED',
                              style: TextStyle(
                                fontSize: 10,
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (appointment['paymentMethod'] != null)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    appointment['paymentMethod'] == 'card'
                                        ? Icons.credit_card_rounded
                                        : Icons.phone_android_rounded,
                                    size: 10,
                                    color: Colors.blue,
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    appointment['paymentMethod']?.toUpperCase() ?? '',
                                    style: TextStyle(
                                      fontSize: 8,
                                      color: Colors.blue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formatDate(appointment['bookingTime'] ?? appointment['slotDate']),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${appointment['slotStart'] ?? ''} - ${appointment['slotEnd'] ?? ''}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: darkText,
                        ),
                      ),
                    ),
                  ],
                ),
                Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Consultation Fee',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '₹${appointment['fees'] ?? '0'}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: primaryBlue,
                          ),
                        ),
                      ],
                    ),
                    if (appointment['paymentStatus'] == 'completed')
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_rounded, color: Colors.green, size: 16),
                            SizedBox(width: 4),
                            Text(
                              'Paid',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (isUpcoming || isToday) ...[
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showStatusDialog(appointment),
                          icon: Icon(Icons.edit_rounded, size: 18),
                          label: Text('Update Status'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryBlue,
                            side: BorderSide(color: primaryBlue),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      // Video Call Button
                      Container(
                        decoration: BoxDecoration(
                          color: secondaryTeal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: Icon(Icons.videocam_rounded, color: secondaryTeal, size: 24),
                          onPressed: () => _navigateToVideoCall(appointment),
                          tooltip: 'Start Video Call',
                        ),
                      ),
                    ],
                  ),
                ],
                if (isPast)
                  Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            _showInvoice(appointment);
                          },
                          icon: Icon(Icons.receipt_rounded, size: 18),
                          label: Text('View Invoice'),
                          style: TextButton.styleFrom(
                            foregroundColor: primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.confirmation_number_rounded, size: 14, color: Colors.grey[400]),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Booking ID: ${appointment['appointmentId']?.substring(0, 8) ?? 'N/A'}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[500],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class QRScannerPage extends StatefulWidget {
  final Function(String?) onScanComplete;

  const QRScannerPage({Key? key, required this.onScanComplete}) : super(key: key);

  @override
  _QRScannerPageState createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<QRScannerPage> {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  bool isProcessing = false;

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Scan Patient QR Code',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Color(0xFF2A6EBB),
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          QRView(
            key: qrKey,
            onQRViewCreated: _onQRViewCreated,
            overlay: QrScannerOverlayShape(
              borderColor: Color(0xFF2A6EBB),
              borderRadius: 20,
              borderLength: 40,
              borderWidth: 8,
              cutOutSize: 300,
            ),
          ),
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 32),
                  SizedBox(height: 8),
                  Text(
                    'Position QR code within the frame',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  if (isProcessing) ...[
                    SizedBox(height: 8),
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    setState(() {
      this.controller = controller;
    });

    controller.scannedDataStream.listen((scanData) {
      if (!isProcessing && scanData.code != null) {
        setState(() {
          isProcessing = true;
        });

        String scannedData = scanData.code!;
        controller.pauseCamera();

        widget.onScanComplete(scannedData);
        Navigator.pop(context);
      }
    });
  }
}

class PatientMedicalHistoryPage extends StatefulWidget {
  final String patientId;

  const PatientMedicalHistoryPage({Key? key, required this.patientId}) : super(key: key);

  @override
  _PatientMedicalHistoryPageState createState() => _PatientMedicalHistoryPageState();
}

class _PatientMedicalHistoryPageState extends State<PatientMedicalHistoryPage> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  bool isLoading = true;
  Map<String, dynamic>? patientInfo;
  List<Map<String, dynamic>> medicalRecords = [];

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();
    _fetchPatientData();
  }

  Future<void> _fetchPatientData() async {
    setState(() {
      isLoading = true;
    });

    try {
      DatabaseEvent patientEvent = await _database.child('patient').child(widget.patientId).once();
      if (patientEvent.snapshot.value != null) {
        patientInfo = Map<String, dynamic>.from(patientEvent.snapshot.value as Map);
      }

      DatabaseEvent recordsEvent = await _database.child('patient_medical_records').child(widget.patientId).once();
      if (recordsEvent.snapshot.value != null) {
        Map<dynamic, dynamic> records = recordsEvent.snapshot.value as Map<dynamic, dynamic>;
        medicalRecords = records.entries.map((entry) {
          return {
            'id': entry.key,
            ...Map<String, dynamic>.from(entry.value),
          };
        }).toList();

        medicalRecords.sort((a, b) {
          DateTime dateA = DateTime.parse(a['uploadDate'] ?? '2000-01-01');
          DateTime dateB = DateTime.parse(b['uploadDate'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        });
      }
    } catch (e) {
      print("Error fetching patient data: $e");
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  String _getFileIcon(String? fileName) {
    if (fileName == null) return '📄';
    String ext = fileName.split('.').last.toLowerCase();
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(ext)) return '🖼️';
    if (ext == 'pdf') return '📕';
    if (['doc', 'docx'].contains(ext)) return '📘';
    return '📄';
  }

  Future<void> _viewFile(String fileUrl, String fileName) async {
    try {
      if (fileUrl.isEmpty) {
        _showSnackBar('File URL is empty', Colors.red);
        return;
      }

      String lowerName = fileName.toLowerCase();

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) {

            // IMAGE FILES
            if (lowerName.endsWith(".jpg") ||
                lowerName.endsWith(".jpeg") ||
                lowerName.endsWith(".png") ||
                lowerName.endsWith(".webp")) {

              return Scaffold(
                appBar: AppBar(
                  title: Text(fileName),
                  backgroundColor: primaryBlue,
                ),
                body: Center(
                  child: InteractiveViewer(
                    child: Image.network(
                      fileUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Center(
                          child: Text("Unable to load image"),
                        );
                      },
                    ),
                  ),
                ),
              );
            }

            // PDF FILES
            else if (lowerName.endsWith(".pdf")) {

              final controller = WebViewController()
                ..setJavaScriptMode(JavaScriptMode.unrestricted)
                ..loadRequest(Uri.parse(fileUrl));

              return Scaffold(
                appBar: AppBar(
                  title: Text(fileName),
                  backgroundColor: primaryBlue,
                ),
                body: WebViewWidget(controller: controller),
              );
            }

            // OTHER FILE TYPES
            else {
              return Scaffold(
                appBar: AppBar(
                  title: Text(fileName),
                  backgroundColor: primaryBlue,
                ),
                body: Center(
                  child: Text("Preview not supported"),
                ),
              );
            }
          },
        ),
      );

    } catch (e) {
      _showSnackBar('Error opening file', Colors.red);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Patient Medical History',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: primaryBlue,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _fetchPatientData,
          ),
        ],
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
        ),
      )
          : SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [primaryBlue, secondaryTeal],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            patientInfo?['name']?.substring(0, 1).toUpperCase() ?? 'P',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              patientInfo?['name'] ?? 'Unknown Patient',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: darkText,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              patientInfo?['email'] ?? 'No email',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.phone_rounded, size: 16, color: primaryBlue),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          patientInfo?['mobile'] ?? 'No mobile',
                          style: TextStyle(fontSize: 14, color: darkText),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.qr_code_rounded, size: 16, color: primaryBlue),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Patient ID: ${widget.patientId.substring(0, 8)}...',
                          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Medical Records (${medicalRecords.length})',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: darkText,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    _fetchPatientData();
                  },
                  icon: Icon(Icons.refresh_rounded, size: 16),
                  label: Text('Refresh'),
                  style: TextButton.styleFrom(
                    foregroundColor: primaryBlue,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            if (medicalRecords.isEmpty)
              Center(
                child: Column(
                  children: [
                    SizedBox(height: 40),
                    Icon(Icons.folder_open_rounded, size: 80, color: Colors.grey[300]),
                    SizedBox(height: 16),
                    Text(
                      'No medical records found',
                      style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                itemCount: medicalRecords.length,
                itemBuilder: (context, index) {
                  final record = medicalRecords[index];
                  return Container(
                    margin: EdgeInsets.only(bottom: 12),
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: primaryBlue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _getFileIcon(record['fileName']),
                                style: TextStyle(fontSize: 24),
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    record['title'] ?? 'Untitled',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: darkText,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: primaryBlue.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          record['recordType'] ?? 'Other',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: primaryBlue,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (record['recordDate'] != null)
                                        Text(
                                          record['recordDate'],
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (record['description']?.isNotEmpty ?? false) ...[
                          SizedBox(height: 8),
                          Text(
                            record['description'],
                            style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                          ),
                        ],
                        if (record['doctorName']?.isNotEmpty ?? false) ...[
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.person_outline_rounded, size: 14, color: Colors.grey[500]),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Dr. ${record['doctorName']}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (record['hospitalName']?.isNotEmpty ?? false) ...[
                          Row(
                            children: [
                              Icon(Icons.local_hospital_outlined, size: 14, color: Colors.grey[500]),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  record['hospitalName'],
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ),
                            ],
                          ),
                        ],
                        SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () {
                                if (record['fileUrl'] != null) {
                                  _viewFile(record['fileUrl'], record['fileName'] ?? 'document.pdf');
                                } else {
                                  _showSnackBar('File not available', Colors.red);
                                }
                              },
                              icon: Icon(Icons.visibility_rounded, size: 16),
                              label: Text('View'),
                              style: TextButton.styleFrom(
                                foregroundColor: primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}