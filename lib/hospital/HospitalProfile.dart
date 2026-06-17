import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class HospitalProfilePage extends StatefulWidget {
  @override
  _HospitalProfilePageState createState() => _HospitalProfilePageState();
}

class _HospitalProfilePageState extends State<HospitalProfilePage> with TickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  String? _hospitalId;
  Map<String, dynamic>? _hospitalData;
  Map<String, dynamic>? _hospitalStats;

  bool _isLoading = true;
  bool _isEditing = false;
  bool _isSaving = false;

  // Controllers for editing
  final TextEditingController _hospitalNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _registrationNumberController = TextEditingController();

  final Color primaryColor = Color(0xFF667EEA);
  final Color secondaryColor = Color(0xFF2A6EBB);
  final Color accentColor = Color(0xFF4ECDC4);
  final Color backgroundColor = Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();
    _getCurrentHospital();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _hospitalNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _registrationNumberController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentHospital() async {
    User? user = _auth.currentUser;
    if (user != null) {
      _hospitalId = user.uid;
      await _fetchHospitalData();
      await _fetchHospitalStats();
    }
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _fetchHospitalData() async {
    if (_hospitalId == null) return;

    try {
      DatabaseEvent event = await _database.child('hospitals').child(_hospitalId!).once();
      if (event.snapshot.value != null) {
        _hospitalData = Map<String, dynamic>.from(event.snapshot.value as Map);

        // Initialize controllers with existing data
        _hospitalNameController.text = _hospitalData?['hospitalName'] ?? '';
        _emailController.text = _hospitalData?['email'] ?? '';
        _phoneController.text = _hospitalData?['phone'] ?? '';
        _addressController.text = _hospitalData?['address'] ?? '';
        _cityController.text = _hospitalData?['city'] ?? '';
        _registrationNumberController.text = _hospitalData?['registrationNumber'] ?? '';
      }
    } catch (e) {
      print('Error fetching hospital data: $e');
    }
  }

  Future<void> _fetchHospitalStats() async {
    if (_hospitalId == null) return;

    try {
      String hospitalName = _hospitalData?['hospitalName'] ?? '';

      // Get doctors count
      DatabaseEvent doctorsEvent = await _database.child('doctorinfo').once();
      int doctorsCount = 0;
      if (doctorsEvent.snapshot.value != null) {
        Map<String, dynamic> doctorsMap = Map<String, dynamic>.from(doctorsEvent.snapshot.value as Map);
        doctorsCount = doctorsMap.values.where((doctor) {
          return doctor['hospital'] == hospitalName;
        }).length;
      }

      // Get appointments count
      DatabaseEvent appointmentsEvent = await _database.child('patient_appointments').once();
      int appointmentsCount = 0;
      if (appointmentsEvent.snapshot.value != null) {
        Map<String, dynamic> appointmentsMap = Map<String, dynamic>.from(appointmentsEvent.snapshot.value as Map);
        appointmentsMap.forEach((patientId, patientAppointments) {
          if (patientAppointments is Map) {
            patientAppointments.forEach((appointmentId, appointmentData) {
              Map<String, dynamic> appointment = Map<String, dynamic>.from(appointmentData as Map);
              if (appointment['hospitalName'] == hospitalName) {
                appointmentsCount++;
              }
            });
          }
        });
      }

      // Get patients count (unique patients from appointments)
      Set<String> uniquePatients = {};
      if (appointmentsEvent.snapshot.value != null) {
        Map<String, dynamic> appointmentsMap = Map<String, dynamic>.from(appointmentsEvent.snapshot.value as Map);
        appointmentsMap.forEach((patientId, patientAppointments) {
          if (patientAppointments is Map) {
            patientAppointments.forEach((appointmentId, appointmentData) {
              Map<String, dynamic> appointment = Map<String, dynamic>.from(appointmentData as Map);
              if (appointment['hospitalName'] == hospitalName) {
                uniquePatients.add(patientId);
              }
            });
          }
        });
      }

      setState(() {
        _hospitalStats = {
          'doctorsCount': doctorsCount,
          'appointmentsCount': appointmentsCount,
          'patientsCount': uniquePatients.length,
          'establishedYear': 2020, // You can add this to your hospital data
        };
      });
    } catch (e) {
      print('Error fetching hospital stats: $e');
    }
  }

  Future<void> _updateHospitalProfile() async {
    if (_hospitalId == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      Map<String, dynamic> updatedData = {
        'hospitalName': _hospitalNameController.text,
        'email': _emailController.text,
        'phone': _phoneController.text,
        'address': _addressController.text,
        'city': _cityController.text,
        'registrationNumber': _registrationNumberController.text,
        'lastUpdated': DateTime.now().toIso8601String(),
      };

      await _database.child('hospitals').child(_hospitalId!).update(updatedData);

      // Update local data
      _hospitalData!.addAll(updatedData);

      setState(() {
        _isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating profile: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch phone dialer')),
      );
    }
  }

  Future<void> _sendEmail(String email) async {
    final Uri launchUri = Uri(
      scheme: 'mailto',
      path: email,
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch email app')),
      );
    }
  }

  Future<void> _openMaps(String address, String city) async {
    String query = Uri.encodeComponent('$address, $city');
    final Uri launchUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open maps')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Hospital Profile',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: primaryColor,
        elevation: 0,
        actions: [
          if (!_isEditing)
            IconButton(
              icon: Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : _hospitalData == null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 80, color: Colors.grey[400]),
            SizedBox(height: 16),
            Text(
              'Hospital data not found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      )
          : FadeTransition(
        opacity: _fadeAnimation,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              // Hospital Header with Logo
              _buildHospitalHeader(),

              SizedBox(height: 20),

              // Stats Cards
              _buildStatsCards(),

              SizedBox(height: 20),


              _isEditing ? _buildEditForm() : _buildHospitalInfo(),

              SizedBox(height: 20),


              _buildRegistrationInfo(),

              SizedBox(height: 20),


              _buildAccountInfo(),

              SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHospitalHeader() {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryColor, secondaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Center(
              child: Text(
                _hospitalData?['hospitalName']?[0] ?? 'H',
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
            ),
          ),
          SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _hospitalData?['hospitalName'] ?? 'Hospital Name',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  _hospitalData?['city'] ?? 'City',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
                SizedBox(height: 8),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified, size: 14, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Verified Hospital',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCards() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Doctors',
            '${_hospitalStats?['doctorsCount'] ?? 0}',
            Icons.medical_services,
            primaryColor,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Appointments',
            '${_hospitalStats?['appointmentsCount'] ?? 0}',
            Icons.calendar_month,
            secondaryColor,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Patients',
            '${_hospitalStats?['patientsCount'] ?? 0}',
            Icons.people,
            accentColor,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A365D),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHospitalInfo() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Text(
                  'Hospital Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            _buildInfoTile(
              Icons.local_hospital,
              'Hospital Name',
              _hospitalData?['hospitalName'] ?? 'N/A',
            ),
            _buildInfoTile(
              Icons.email,
              'Email Address',
              _hospitalData?['email'] ?? 'N/A',
              isContact: true,
              onTap: () => _sendEmail(_hospitalData?['email'] ?? ''),
            ),
            _buildInfoTile(
              Icons.phone,
              'Phone Number',
              _hospitalData?['phone'] ?? 'N/A',
              isContact: true,
              onTap: () => _makePhoneCall(_hospitalData?['phone'] ?? ''),
            ),
            _buildInfoTile(
              Icons.location_on,
              'Address',
              '${_hospitalData?['address'] ?? 'N/A'}, ${_hospitalData?['city'] ?? ''}',
              isContact: true,
              onTap: () => _openMaps(
                _hospitalData?['address'] ?? '',
                _hospitalData?['city'] ?? '',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value, {bool isContact = false, VoidCallback? onTap}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primaryColor, size: 18),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isContact ? primaryColor : Color(0xFF1A365D),
                      decoration: isContact ? TextDecoration.underline : null,
                    ),
                  ),
                ],
              ),
            ),
            if (isContact)
              Icon(Icons.open_in_new, size: 16, color: primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _buildEditForm() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.edit, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Text(
                  'Edit Hospital Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
            SizedBox(height: 20),

            _buildEditField(
              controller: _hospitalNameController,
              label: 'Hospital Name',
              icon: Icons.local_hospital,
            ),
            SizedBox(height: 16),

            _buildEditField(
              controller: _emailController,
              label: 'Email Address',
              icon: Icons.email,
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: 16),

            _buildEditField(
              controller: _phoneController,
              label: 'Phone Number',
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            SizedBox(height: 16),

            _buildEditField(
              controller: _addressController,
              label: 'Address',
              icon: Icons.location_on,
            ),
            SizedBox(height: 16),

            _buildEditField(
              controller: _cityController,
              label: 'City',
              icon: Icons.location_city,
            ),
            SizedBox(height: 16),

            _buildEditField(
              controller: _registrationNumberController,
              label: 'Registration Number',
              icon: Icons.badge,
              readOnly: true, // Registration number should not be editable
            ),

            SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () {
                      setState(() {
                        _isEditing = false;
                        // Reset controllers to original values
                        _hospitalNameController.text = _hospitalData?['hospitalName'] ?? '';
                        _emailController.text = _hospitalData?['email'] ?? '';
                        _phoneController.text = _hospitalData?['phone'] ?? '';
                        _addressController.text = _hospitalData?['address'] ?? '';
                        _cityController.text = _hospitalData?['city'] ?? '';
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey[700],
                      side: BorderSide(color: Colors.grey[300]!),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text('Cancel'),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _updateHospitalProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _isSaving
                        ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : Text('Save Changes'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool readOnly = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: primaryColor, size: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        filled: true,
        fillColor: readOnly ? Colors.grey[50] : Colors.white,
      ),
    );
  }

  Widget _buildQuickActions() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.quickreply, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.medical_services,
                    label: 'Manage Doctors',
                    color: primaryColor,
                    onTap: () {
                      Navigator.pushNamed(context, '/manage_doctors');
                    },
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.calendar_month,
                    label: 'Appointments',
                    color: secondaryColor,
                    onTap: () {
                      Navigator.pushNamed(context, '/hospital_appointments');
                    },
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.analytics,
                    label: 'Reports',
                    color: accentColor,
                    onTap: () {
                      Navigator.pushNamed(context, '/hospital_reports');
                    },
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.settings,
                    label: 'Settings',
                    color: Colors.orange,
                    onTap: () {
                      Navigator.pushNamed(context, '/hospital_settings');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegistrationInfo() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.badge, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Text(
                  'Registration Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            _buildInfoRow('Registration Number', _hospitalData?['registrationNumber'] ?? 'N/A'),
            _buildInfoRow('Registered On', _formatDate(_hospitalData?['createdAt'])),
            _buildInfoRow('Last Updated', _formatDate(_hospitalData?['lastUpdated'])),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountInfo() {
    User? user = _auth.currentUser;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.account_circle, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Text(
                  'Account Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A365D),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            _buildInfoRow('Account Email', user?.email ?? 'N/A'),
            _buildInfoRow('User ID', _hospitalId?.substring(0, 8) ?? 'N/A'),
            _buildInfoRow('Account Status', 'Active', isStatus: true),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isStatus = false}) {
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
          if (isStatus)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A365D),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      DateTime date = DateTime.parse(dateString);
      return DateFormat('dd MMM yyyy, hh:mm a').format(date);
    } catch (e) {
      return dateString;
    }
  }
}