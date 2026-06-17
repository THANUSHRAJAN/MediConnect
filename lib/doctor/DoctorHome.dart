import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'UpdateTreatmentPage.dart';
import 'ViewAppointments.dart';
import 'Availability.dart';
import 'DoctorLogin.dart';

class DoctorHome extends StatefulWidget {
  @override
  State<DoctorHome> createState() => _DoctorHomeState();
}

class _DoctorHomeState extends State<DoctorHome> with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  int _currentIndex = 0;


  String doctorName = "Loading...";
  String doctorEmail = "";
  String doctorLocation = "";
  String doctorMobile = "";
  String doctorStatus = "";
  bool _isDataLoaded = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color accentGreen = Color(0xFFA8E6CF);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color darkText = Color(0xFF1A365D);

  final List<Widget> _pages = [
    DoctorDashboardContent(),
    AddPage(),
    DoctorAppointmentsPage(),
    DoctorCompletedTreatmentsPage(),

  ];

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

    _fetchDoctorData();
  }

  Future<void> _fetchDoctorData() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        DatabaseReference doctorRef = FirebaseDatabase.instance.ref().child('doctor').child(user.uid);
        DatabaseEvent event = await doctorRef.once();
        DataSnapshot snapshot = event.snapshot;

        if (snapshot.value != null) {
          Map<dynamic, dynamic> doctorData = snapshot.value as Map<dynamic, dynamic>;

          setState(() {
            doctorName = doctorData['name'] ?? 'Unknown Doctor';
            doctorEmail = doctorData['email'] ?? user.email ?? '';
            doctorLocation = doctorData['location'] ?? 'Location not set';
            doctorMobile = doctorData['mobile'] ?? '';
            doctorStatus = doctorData['status'] ?? 'active';
            _isDataLoaded = true;
          });
        } else {
          setState(() {
            doctorName = user.displayName ?? 'Doctor';
            doctorEmail = user.email ?? '';
            _isDataLoaded = true;
          });
        }
      }
    } catch (e) {
      print("Error fetching doctor data: $e");
      setState(() {
        doctorName = "Doctor";
        doctorEmail = FirebaseAuth.instance.currentUser?.email ?? '';
        _isDataLoaded = true;
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final bool? shouldLogout = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return _buildLogoutConfirmationDialog();
      },
    );

    if (shouldLogout == null || !shouldLogout) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.signOut();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => DoctorLogin()),
            (route) => false,
      );
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed. Please try again.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Widget _buildLogoutConfirmationDialog() {
    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.logout, color: primaryBlue, size: 24),
          ),
          SizedBox(width: 12),
          Text(
            'Confirm Logout',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: darkText,
              fontSize: 20,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Are you sure you want to logout?',
            style: TextStyle(fontSize: 16, color: Colors.grey[700]),
          ),
          SizedBox(height: 8),
          Text(
            'You will need to login again to access patient records.',
            style: TextStyle(fontSize: 14, color: Colors.grey[600], fontStyle: FontStyle.italic),
          ),
        ],
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      actionsPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(
            foregroundColor: Colors.grey[700],
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red[600],
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 2,
          ),
          child: Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryBlue, secondaryTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: primaryBlue.withOpacity(0.3),
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(Icons.medical_services_rounded, size: 22, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text(
              'HealMate',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),


          ],
        ),
        backgroundColor: primaryBlue,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          Container(
            margin: EdgeInsets.only(right: 16),
            child: _isLoading
                ? SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
                : IconButton(
              icon: Icon(Icons.logout_rounded, color: Colors.white),
              onPressed: _logout,
              tooltip: 'Logout',
            ),
          ),
        ],
      ),
      drawer: _buildDoctorDrawer(),
      body: _isDataLoaded
          ? FadeTransition(
        opacity: _fadeAnimation,
        child: _pages[_currentIndex],
      )
          : Center(
        child: CircularProgressIndicator(color: primaryBlue),
      ),
      bottomNavigationBar: _buildDoctorBottomNav(),
    );
  }

  Widget _buildDoctorDrawer() {
    final user = FirebaseAuth.instance.currentUser;

    return Drawer(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [primaryBlue.withOpacity(0.95), backgroundColor],
          ),
        ),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryBlue, secondaryTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              accountName: Text(
                "Dr. ${doctorName}",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              accountEmail: Text(
                doctorEmail,
                style: TextStyle(fontSize: 14),
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Text(
                  doctorName.isNotEmpty ? doctorName[0].toUpperCase() : "D",
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: primaryBlue),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    if (doctorLocation.isNotEmpty)
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined, size: 16, color: Colors.white70),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              doctorLocation,
                              style: TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    if (doctorMobile.isNotEmpty) ...[
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.phone_outlined, size: 16, color: Colors.white70),
                          SizedBox(width: 8),
                          Text(
                            doctorMobile,
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.dashboard_rounded,
              title: 'Dashboard',
              index: 0,
              count: null,
            ),
            _buildDrawerItem(
              icon: Icons.event_available_rounded,
              title: 'Availability',
              index: 1,
              count: null,
            ),
            _buildDrawerItem(
              icon: Icons.calendar_month_rounded,
              title: 'Appointments',
              index: 2,
              count: null,
            ),
            _buildDrawerItem(
              icon: Icons.receipt_long_rounded,
              title: 'Prescriptions',
              index: 3,
              count: null,
            ),

            Divider(color: Colors.grey[300], thickness: 1, height: 32),

          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required int index,
    String? count,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _currentIndex == index ? primaryBlue.withOpacity(0.1) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _currentIndex == index ? primaryBlue.withOpacity(0.15) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, color: _currentIndex == index ? primaryBlue : darkText, size: 24),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: _currentIndex == index ? primaryBlue : darkText,
            fontWeight: _currentIndex == index ? FontWeight.w700 : FontWeight.w500,
            fontSize: 16,
          ),
        ),
        trailing: count != null
            ? Container(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: primaryBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            count,
            style: TextStyle(color: primaryBlue, fontWeight: FontWeight.w600, fontSize: 13),
          ),
        )
            : null,
        onTap: () {
          if (index < _pages.length) setState(() => _currentIndex = index);
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildDoctorBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            spreadRadius: 2,
            offset: Offset(0, -5),
          ),
        ],
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          backgroundColor: Colors.white,
          selectedItemColor: primaryBlue,
          unselectedItemColor: Colors.grey[500],
          selectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          unselectedLabelStyle: TextStyle(fontSize: 11),
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          onTap: (index) => setState(() => _currentIndex = index),
          items: [
            _buildNavItem(Icons.dashboard_outlined, Icons.dashboard_rounded, 'Home', 0),
            _buildNavItem(Icons.event_available_outlined, Icons.event_available_rounded, 'Availability', 1),
            _buildNavItem(Icons.calendar_today_outlined, Icons.calendar_month_rounded, 'Appointments', 2),
            _buildNavItem(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Prescriptions', 3),

          ],
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem(IconData icon, IconData activeIcon, String label, int index) {
    return BottomNavigationBarItem(
      icon: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _currentIndex == index ? primaryBlue.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 24),
      ),
      activeIcon: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: primaryBlue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(activeIcon, size: 24, color: primaryBlue),
      ),
      label: label,
    );
  }
}

class DoctorDashboardContent extends StatelessWidget {
  final Color primaryBlue = Color(0xFF2A6EBB);
  final Color secondaryTeal = Color(0xFF4ECDC4);
  final Color accentGreen = Color(0xFFA8E6CF);
  final Color darkText = Color(0xFF1A365D);

  // Updated Carousel Items with new content
  final List<Map<String, dynamic>> carouselItems = [
    {
      'title': 'Set Availability',
      'description': 'Manage your working hours',
      'icon': Icons.access_time_rounded,
      'color': Color(0xFF2A6EBB),
      'action': 'Update Schedule',
      'gradient': [Color(0xFF2A6EBB), Color(0xFF4ECDC4)],
    },
    {
      'title': 'View Appointments',
      'description': 'Check your scheduled appointments',
      'icon': Icons.calendar_month_rounded,
      'color': Color(0xFF4ECDC4),
      'action': '8 Today',
      'gradient': [Color(0xFF4ECDC4), Color(0xFF2A6EBB)],
    },
    {
      'title': 'Add Prescriptions',
      'description': 'Create new prescriptions',
      'icon': Icons.note_add_rounded,
      'color': Color(0xFFFF9800),
      'action': 'Write Now',
      'gradient': [Color(0xFFFF9800), Color(0xFFFFB74D)],
    },
    {
      'title': 'View Reports',
      'description': 'Scan QR to access patient reports',
      'icon': Icons.qr_code_scanner_rounded,
      'color': Color(0xFF9C27B0),
      'action': 'Scan QR',
      'gradient': [Color(0xFF9C27B0), Color(0xFFBA68C8)],
    },
  ];

  final List<Map<String, dynamic>> upcomingAppointments = [
    {
      'patient': 'Sarah Johnson',
      'time': '09:30 AM',
      'type': 'Regular Checkup',
      'avatar': 'SJ',
      'status': 'Confirmed',
    },
    {
      'patient': 'Michael Chen',
      'time': '10:45 AM',
      'type': 'Follow-up',
      'avatar': 'MC',
      'status': 'Waiting',
    },
    {
      'patient': 'Emily Davis',
      'time': '11:30 AM',
      'type': 'Consultation',
      'avatar': 'ED',
      'status': 'Confirmed',
    },
    {
      'patient': 'Robert Wilson',
      'time': '02:15 PM',
      'type': 'Emergency',
      'avatar': 'RW',
      'status': 'Urgent',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final doctorHomeState = context.findAncestorStateOfType<_DoctorHomeState>();
    String doctorName = doctorHomeState?.doctorName ?? "Doctor";

    return SingleChildScrollView(
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Welcome Card (Top)
          _buildWelcomeCard(doctorName, doctorHomeState),
          SizedBox(height: 25),

          // 2. Action Carousel (Replacing Stats Carousel)
          _buildActionCarousel(),
          SizedBox(height: 30),

          // 3. Quick Actions
          _buildQuickActions(),

          SizedBox(height: 30),


          _buildAboutApp(),
          SizedBox(height: 30),
        ],
      ),
    );
  }

  // Welcome Card Widget
  Widget _buildWelcomeCard(String doctorName, _DoctorHomeState? doctorHomeState) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [primaryBlue, secondaryTeal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryBlue.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 2,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.medical_services_rounded, color: Colors.white, size: 32),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome, Dr. ${doctorName}! 👨‍⚕️',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now()),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 20),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.fiber_manual_record_rounded, size: 12, color: Colors.green[300]),
                SizedBox(width: 8),
                Text(
                  'You\'re on duty',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          if (doctorHomeState?.doctorLocation != null && doctorHomeState!.doctorLocation.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 16, color: Colors.white70),
                  SizedBox(width: 4),
                  Text(
                    doctorHomeState.doctorLocation,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // New Action Carousel Widget
  Widget _buildActionCarousel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 16),
          child: Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: darkText,
            ),
          ),
        ),
        Container(
          height: 200,
          child: CarouselSlider(
            options: CarouselOptions(
              height: 250,
              autoPlay: true,
              enlargeCenterPage: true,
              viewportFraction: 0.85,
              autoPlayInterval: Duration(seconds: 4),
              autoPlayAnimationDuration: Duration(milliseconds: 800),
              autoPlayCurve: Curves.fastOutSlowIn,
            ),
            items: carouselItems.map((item) {
              return Builder(
                builder: (BuildContext context) {
                  return GestureDetector(
                    onTap: () {
                      // Handle navigation based on item
                      _handleActionTap(context, item['title']);
                    },
                    child: Container(
                      width: MediaQuery.of(context).size.width,
                      margin: EdgeInsets.symmetric(horizontal: 5),
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: item['gradient'] as List<Color>,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: (item['color'] as Color).withOpacity(0.3),
                            blurRadius: 15,
                            spreadRadius: 2,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Icon with background
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              item['icon'] as IconData,
                              size: 32,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 12),
                          // Title
                          Text(
                            item['title'] as String,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 4),
                          // Description
                          Text(
                            item['description'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.9),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 8),
                          // Action Chip
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item['action'] as String,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // Handle action taps
  void _handleActionTap(BuildContext context, String title) {
    switch(title) {
      case 'Set Availability':
      // Navigate to availability settings
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening Availability Settings')),
        );
        break;
      case 'View Appointments':
      // Navigate to appointments page
        final doctorHomeState = context.findAncestorStateOfType<_DoctorHomeState>();
        doctorHomeState?.setState(() {
          // This would need a method to change bottom nav index
          // For now, we'll show a snackbar
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening Appointments')),
        );
        break;
      case 'Add Prescriptions':
      // Navigate to prescriptions page
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening Prescription Creator')),
        );
        break;
      case 'View Reports':
      // Open QR scanner
        _showQRScannerDialog(context);
        break;
    }
  }

  // QR Scanner Dialog
  void _showQRScannerDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.qr_code_scanner_rounded, color: primaryBlue),
              ),
              SizedBox(width: 12),
              Text(
                'Scan Patient QR',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: darkText,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 200,
                width: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: primaryBlue.withOpacity(0.3),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.qr_code_2_rounded,
                        size: 80,
                        color: primaryBlue.withOpacity(0.3),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Camera Preview',
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Position QR code in frame',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Scan patient\'s QR code to access their medical reports and history',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 13,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                // Simulate successful scan
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.white),
                        SizedBox(width: 8),
                        Text('QR Code Scanned Successfully'),
                      ],
                    ),
                    backgroundColor: primaryBlue,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text('Start Scanning'),
            ),
          ],
        );
      },
    );
  }

  // Quick Actions Widget (Smaller cards below carousel)
  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'Frequently Used',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: darkText),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.video_call_rounded,
                label: 'Start Video Call',
                color: Colors.purple,
                onTap: () {},
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.message_rounded,
                label: 'Messages',
                color: Colors.green,
                onTap: () {},
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.analytics_rounded,
                label: 'Analytics',
                color: Colors.orange,
                onTap: () {},
              ),
            ),
          ],
        ),
      ],
    );
  }


  Widget _buildRecentPatients() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            spreadRadius: 2,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: secondaryTeal.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.people_alt_rounded, color: secondaryTeal, size: 20),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Recent Patients',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: darkText,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () {},
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size(50, 30),
                ),
                child: Text('View All', style: TextStyle(color: primaryBlue, fontSize: 13)),
              ),
            ],
          ),
          SizedBox(height: 16),
          _buildRecentPatientTile(
            name: 'Alice Thompson',
            age: '32',
            condition: 'Hypertension',
            time: '2 hours ago',
            urgent: false,
          ),
          Divider(height: 24),
          _buildRecentPatientTile(
            name: 'David Miller',
            age: '45',
            condition: 'Diabetes Type 2',
            time: '3 hours ago',
            urgent: false,
          ),
          Divider(height: 24),
          _buildRecentPatientTile(
            name: 'Sophie Williams',
            age: '28',
            condition: 'Migraine',
            time: '5 hours ago',
            urgent: true,
          ),
        ],
      ),
    );
  }

  // About App Widget (Enhanced)
  Widget _buildAboutApp() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primaryBlue.withOpacity(0.05),
            secondaryTeal.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: primaryBlue.withOpacity(0.2),
          width: 1,
        ),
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
                child: Icon(Icons.info_outline_rounded, color: primaryBlue, size: 24),
              ),
              SizedBox(width: 12),
              Text(
                'About HealMate',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: darkText,
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            'HealMate is a comprehensive healthcare platform designed to streamline patient management, appointment scheduling, and medical record keeping. Trusted by 500+ healthcare professionals.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              height: 1.5,
            ),
          ),
          SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [

              _buildFeatureChip('E-Prescriptions', Icons.medication_rounded),
              _buildFeatureChip('Telemedicine', Icons.videocam_rounded),
              _buildFeatureChip('QR Reports', Icons.qr_code_rounded),
              _buildFeatureChip('24/7 Support', Icons.support_agent_rounded),
            ],
          ),

        ],
      ),
    );
  }

  // Feature Chip Widget
  Widget _buildFeatureChip(String label, IconData icon) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: primaryBlue),
          SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: darkText, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // Statistic Widget
  Widget _buildStatistic(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: primaryBlue,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  // Quick Action Card
  Widget _buildQuickActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 24, color: color),
            ),
            SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: darkText),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildRecentPatientTile({
    required String name,
    required String age,
    required String condition,
    required String time,
    required bool urgent,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: urgent ? Colors.red[100] : primaryBlue.withOpacity(0.1),
          child: Text(
            name.substring(0, 1),
            style: TextStyle(
              color: urgent ? Colors.red[700] : primaryBlue,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    name,
                    style: TextStyle(fontWeight: FontWeight.w600, color: darkText, fontSize: 14),
                  ),
                  if (urgent) ...[
                    SizedBox(width: 6),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red[100],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Urgent',
                        style: TextStyle(color: Colors.red[700], fontSize: 9, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 2),
              Text(
                '$age yrs • $condition',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          time,
          style: TextStyle(color: Colors.grey[500], fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

