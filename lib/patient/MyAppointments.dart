import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

import 'PatientVideocall.dart';


class MyAppointmentsPage extends StatefulWidget {
  @override
  _MyAppointmentsPageState createState() => _MyAppointmentsPageState();
}

class _MyAppointmentsPageState extends State<MyAppointmentsPage> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  bool isLoading = true;
  String? userId;

  // Appointments lists
  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> pastAppointments = [];
  List<Map<String, dynamic>> cancelledAppointments = [];

  // Selected tab
  int selectedTab = 0; // 0: Upcoming, 1: Past, 2: Cancelled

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

    _getCurrentUser();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentUser() async {
    User? user = _auth.currentUser;
    if (user != null) {
      setState(() {
        userId = user.uid;
      });
      await _fetchAppointments();
    }
  }

  Future<void> _fetchAppointments() async {
    setState(() {
      isLoading = true;
    });

    try {
      // Fetch from patient_appointments node
      DatabaseEvent event = await _database.child('patient_appointments').child(userId!).once();
      DataSnapshot snapshot = event.snapshot;

      if (snapshot.value != null) {
        Map<dynamic, dynamic> appointmentsMap = snapshot.value as Map<dynamic, dynamic>;

        List<Map<String, dynamic>> allAppointments = appointmentsMap.entries.map((entry) {
          Map<String, dynamic> appointment = Map<String, dynamic>.from(entry.value);
          appointment['appointmentId'] = entry.key;
          return appointment;
        }).toList();

        // Sort by date (newest first)
        allAppointments.sort((a, b) {
          DateTime dateA = DateTime.parse(a['bookingTime'] ?? a['slotDate'] ?? '2000-01-01');
          DateTime dateB = DateTime.parse(b['bookingTime'] ?? b['slotDate'] ?? '2000-01-01');
          return dateB.compareTo(dateA);
        });

        // Categorize appointments
        setState(() {
          upcomingAppointments = allAppointments.where((app) {
            return app['status'] == 'confirmed' && _isUpcoming(app);
          }).toList();

          pastAppointments = allAppointments.where((app) {
            return app['status'] == 'confirmed' && !_isUpcoming(app);
          }).toList();

          cancelledAppointments = allAppointments.where((app) {
            return app['status'] == 'cancelled';
          }).toList();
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
      // Check if appointment date is today or future
      String dateStr = appointment['slotDate'] ??
          appointment['bookingTime']?.substring(0, 10) ??
          DateTime.now().toIso8601String().substring(0, 10);

      DateTime appointmentDate = DateTime.parse(dateStr);
      DateTime today = DateTime.now();

      // If same day, check if time is still in future
      if (appointmentDate.year == today.year &&
          appointmentDate.month == today.month &&
          appointmentDate.day == today.day) {

        // Parse slot time
        String slotTime = appointment['slotStart'] ?? '00:00';
        // Convert time string to comparable format
        return true; // Consider same day appointments as upcoming
      }

      return appointmentDate.isAfter(today);
    } catch (e) {
      return true; // Default to upcoming if can't parse
    }
  }

  Future<void> _cancelAppointment(Map<String, dynamic> appointment) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('Cancel Appointment?'),
          content: Text('Are you sure you want to cancel this appointment?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('No'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text('Yes, Cancel'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() {
      isLoading = true;
    });

    try {
      String appointmentId = appointment['appointmentId'];

      // Update in patient_appointments
      await _database.child('patient_appointments').child(userId!).child(appointmentId).update({
        'status': 'cancelled',
        'cancelledAt': DateTime.now().toIso8601String(),
      });

      // Update in main appointments node
      await _database.child('appointments').child(appointmentId).update({
        'status': 'cancelled',
        'cancelledAt': DateTime.now().toIso8601String(),
      });

      // Free up the slot (remove from booked_slots)
      String doctorId = appointment['doctorId'];
      String slotId = appointment['slotId'];

      if (doctorId != null && slotId != null) {
        await _database.child('booked_slots').child(doctorId).child(slotId).remove();
      }

      // Refresh appointments
      await _fetchAppointments();

      _showSnackBar('Appointment cancelled successfully', Colors.green);
    } catch (e) {
      print("Error cancelling appointment: $e");
      _showSnackBar('Error cancelling appointment', Colors.red);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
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
        // Handle simple date format
        return dateStr;
      }
    } catch (e) {
      return dateStr;
    }
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    return timeStr;
  }

  void _navigateToVideoCall(Map<String, dynamic> appointment) {
    // Extract patient details from appointment
    Map<String, dynamic> patientDetails = {
      'patientId': userId ?? '',
      'patientName': appointment['patientName'] ?? 'Patient',
      'patientEmail': appointment['patientEmail'] ?? '',
      'patientPhone': appointment['patientPhone'] ?? '',
    };

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PatientVideoConsultationPage(
          appointment: appointment,
          doctorId: appointment['doctorId'] ?? '',
          doctorName: appointment['doctorName'] ?? 'Doctor',
          patientDetails: patientDetails,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'My Appointments',
          style: TextStyle(
            color: darkText,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: darkText),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
        ),
      )
          : Column(
        children: [
          // Tab Bar
          Container(
            color: Colors.white,
            child: Row(
              children: [
                _buildTab('Upcoming', 0, upcomingAppointments.length),
                _buildTab('Past', 1, pastAppointments.length),
                _buildTab('Cancelled', 2, cancelledAppointments.length),
              ],
            ),
          ),

          // Appointments List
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

  Widget _buildTab(String title, int index, int count) {
    bool isSelected = selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedTab = index;
          });
        },
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? primaryBlue : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? primaryBlue : Colors.grey[600],
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 15,
                ),
              ),
              if (count > 0) ...[
                SizedBox(width: 6),
                Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isSelected ? primaryBlue : Colors.grey[400],
                    shape: BoxShape.circle,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppointmentsList() {
    List<Map<String, dynamic>> currentList;
    String emptyMessage;
    IconData emptyIcon;

    switch (selectedTab) {
      case 0:
        currentList = upcomingAppointments;
        emptyMessage = 'No upcoming appointments';
        emptyIcon = Icons.calendar_today_rounded;
        break;
      case 1:
        currentList = pastAppointments;
        emptyMessage = 'No past appointments';
        emptyIcon = Icons.history_rounded;
        break;
      case 2:
        currentList = cancelledAppointments;
        emptyMessage = 'No cancelled appointments';
        emptyIcon = Icons.cancel_rounded;
        break;
      default:
        currentList = [];
        emptyMessage = '';
        emptyIcon = Icons.error;
    }

    if (currentList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              emptyIcon,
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
            SizedBox(height: 8),
            Text(
              'Your appointments will appear here',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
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
    bool isUpcoming = selectedTab == 0;
    bool isCancelled = selectedTab == 2;

    Color statusColor = isCancelled
        ? Colors.red
        : isUpcoming
        ? Colors.green
        : Colors.grey;

    String statusText = isCancelled
        ? 'Cancelled'
        : isUpcoming
        ? 'Confirmed'
        : 'Completed';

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
          // Header with Doctor Info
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
                      _getDoctorInitials(appointment['doctorName'] ?? 'Dr.'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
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
                        appointment['doctorName'] ?? 'Doctor',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: primaryBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              appointment['doctorSpecialist'] ?? 'General',
                              style: TextStyle(
                                fontSize: 11,
                                color: primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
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

          // Appointment Details
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                // Date & Time
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Text(
                      _formatDate(appointment['bookingTime'] ?? appointment['slotDate']),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),

                // Slot Time
                Row(
                  children: [
                    Icon(Icons.access_time_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Text(
                      '${appointment['slotStart'] ?? ''} - ${appointment['slotEnd'] ?? ''}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),

                // Hospital
                Row(
                  children: [
                    Icon(Icons.local_hospital_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        appointment['hospitalName'] ?? appointment['doctorLocation'] ?? 'Hospital',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),

                // Location
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, size: 16, color: primaryBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        appointment['doctorLocation'] ?? 'Location not specified',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),

                Divider(height: 24),

                // Fee and Actions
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
                    if (isUpcoming)
                      Row(
                        children: [
                          // Video Call Button
                          Container(
                            decoration: BoxDecoration(
                              color: secondaryTeal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.videocam_rounded, color: secondaryTeal, size: 22),
                              onPressed: () => _navigateToVideoCall(appointment),
                              tooltip: 'Join Video Call',
                            ),
                          ),
                          SizedBox(width: 8),
                          // Cancel Button
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.cancel_rounded, color: Colors.red, size: 22),
                              onPressed: () => _cancelAppointment(appointment),
                            ),
                          ),
                        ],
                      ),
                    if (!isUpcoming && !isCancelled)
                      Row(
                        children: [
                          // Invoice Button
                          Container(
                            decoration: BoxDecoration(
                              color: secondaryTeal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.receipt_rounded, color: secondaryTeal, size: 22),
                              onPressed: () {
                                _showInvoice(appointment);
                              },
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Booking ID Footer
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
                Text(
                  'Booking ID: ${appointment['appointmentId']?.substring(0, 8) ?? 'N/A'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                  ),
                ),
                Spacer(),
                if (appointment['paymentMethod'] != null)
                  Row(
                    children: [
                      Icon(
                        appointment['paymentMethod'] == 'card'
                            ? Icons.credit_card_rounded
                            : Icons.phone_android_rounded,
                        size: 12,
                        color: Colors.grey[400],
                      ),
                      SizedBox(width: 4),
                      Text(
                        appointment['paymentMethod']?.toUpperCase() ?? '',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getDoctorInitials(String name) {
    List<String> parts = name.split(' ');
    if (parts.length >= 2) {
      return parts[0][0] + parts[1][0];
    }
    return name[0];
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
                    Text(
                      'Payment Receipt',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20),

                _buildInvoiceRow('Booking ID', appointment['appointmentId']?.substring(0, 8) ?? 'N/A'),
                _buildInvoiceRow('Doctor', appointment['doctorName'] ?? 'N/A'),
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
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
              color: isHighlight ? Colors.green : darkText,
            ),
          ),
        ],
      ),
    );
  }
}