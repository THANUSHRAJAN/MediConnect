import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'DoctorHome.dart';
import 'DoctorLogin.dart';

class AddPage extends StatefulWidget {
  @override
  _AddPageState createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _database = FirebaseDatabase.instance.ref();
  final _auth = FirebaseAuth.instance;

  bool isLoader = false;
  bool isLoadingData = true;
  String? currentUserId;


  TextEditingController nameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController contactController = TextEditingController();
  TextEditingController locationController = TextEditingController();
  TextEditingController specialistController = TextEditingController();
  TextEditingController hospitalController = TextEditingController();
  TextEditingController timeAvailableController = TextEditingController();
  TextEditingController feeController = TextEditingController();
  TextEditingController aboutController = TextEditingController();


  TextEditingController experienceController = TextEditingController();
  TextEditingController qualificationsController = TextEditingController();
  TextEditingController languagesController = TextEditingController();
  TextEditingController registrationNoController = TextEditingController();


  List<String> workingDays = [];
  final List<String> weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];


  List<Map<String, dynamic>> timeSlots = [];


  TimeOfDay? slotStartTime;
  TimeOfDay? slotEndTime;
  TextEditingController slotDurationController = TextEditingController();
  String selectedDurationUnit = 'minutes';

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


    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: primaryBlue,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    _fetchCurrentUserData();
  }

  Future<void> _fetchCurrentUserData() async {
    setState(() {
      isLoadingData = true;
    });

    try {

      User? currentUser = _auth.currentUser;

      if (currentUser != null) {
        currentUserId = currentUser.uid;


        DatabaseEvent doctorEvent = await _database.child('doctor').child(currentUserId!).once();
        DataSnapshot doctorSnapshot = doctorEvent.snapshot;

        if (doctorSnapshot.value != null) {
          Map<dynamic, dynamic> doctorData = doctorSnapshot.value as Map<dynamic, dynamic>;


          nameController.text = doctorData['name'] ?? '';
          emailController.text = doctorData['email'] ?? currentUser.email ?? '';
          contactController.text = doctorData['mobile'] ?? '';
          locationController.text = doctorData['location'] ?? '';
        }


        DatabaseEvent infoEvent = await _database.child('doctorinfo').child(currentUserId!).once();
        DataSnapshot infoSnapshot = infoEvent.snapshot;

        if (infoSnapshot.value != null) {
          Map<dynamic, dynamic> infoData = infoSnapshot.value as Map<dynamic, dynamic>;


          specialistController.text = infoData['specialist'] ?? '';
          hospitalController.text = infoData['hospital'] ?? '';
          timeAvailableController.text = infoData['avail'] ?? '';
          feeController.text = infoData['fees'] ?? '';
          aboutController.text = infoData['about'] ?? '';
          experienceController.text = infoData['experience'] ?? '';
          qualificationsController.text = infoData['qualifications'] ?? '';
          languagesController.text = infoData['languages'] ?? '';
          registrationNoController.text = infoData['registrationNo'] ?? '';


          if (infoData['workingDays'] != null) {
            workingDays = List<String>.from(infoData['workingDays']);
          }


          if (infoData['timeSlots'] != null) {
            timeSlots = List<Map<String, dynamic>>.from(infoData['timeSlots']);
          }
        }
      } else {

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => DoctorLogin()),
        );
      }
    } catch (e) {
      print("Error fetching user data: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading your data. Please try again.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      setState(() {
        isLoadingData = false;
      });
    }
  }

  Future<void> _selectTime(BuildContext context, bool isStartTime) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryBlue,
              secondary: secondaryTeal,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isStartTime) {
          slotStartTime = picked;
        } else {
          slotEndTime = picked;
        }
      });
    }
  }

  void _addTimeSlot() {
    if (slotStartTime != null && slotEndTime != null) {

      int startInMinutes = slotStartTime!.hour * 60 + slotStartTime!.minute;
      int endInMinutes = slotEndTime!.hour * 60 + slotEndTime!.minute;

      if (endInMinutes <= startInMinutes) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('End time must be after start time'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }


      int durationMinutes = endInMinutes - startInMinutes;
      String durationText = _formatDuration(durationMinutes);


      bool hasOverlap = timeSlots.any((slot) {
        int existingStart = slot['startHour'] * 60 + slot['startMinute'];
        int existingEnd = slot['endHour'] * 60 + slot['endMinute'];

        return (startInMinutes < existingEnd && endInMinutes > existingStart);
      });

      if (hasOverlap) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('This time slot overlaps with an existing slot'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      setState(() {
        timeSlots.add({
          'startHour': slotStartTime!.hour,
          'startMinute': slotStartTime!.minute,
          'endHour': slotEndTime!.hour,
          'endMinute': slotEndTime!.minute,
          'startFormatted': slotStartTime!.format(context),
          'endFormatted': slotEndTime!.format(context),
          'duration': durationMinutes,
          'durationText': durationText,
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
        });


        slotStartTime = null;
        slotEndTime = null;
      });
    }
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) {
      return '$minutes min';
    } else {
      int hours = minutes ~/ 60;
      int remainingMinutes = minutes % 60;
      if (remainingMinutes == 0) {
        return '$hours hr${hours > 1 ? 's' : ''}';
      } else {
        return '$hours hr ${remainingMinutes} min';
      }
    }
  }

  void _removeTimeSlot(String id) {
    setState(() {
      timeSlots.removeWhere((slot) => slot['id'] == id);
    });
  }

  String _formatTimeOfDay(TimeOfDay? time) {
    if (time == null) return 'Select';
    return time.format(context);
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        isLoader = true;
      });

      try {
        if (currentUserId == null) {
          throw Exception('User not logged in');
        }

        Map<String, dynamic> userData = {
          'name': nameController.text,
          'email': emailController.text,
          'contact': contactController.text,
          'location': locationController.text,
          'specialist': specialistController.text,
          'hospital': hospitalController.text,
          'avail': timeAvailableController.text,
          'fees': feeController.text,
          'about': aboutController.text,
          'experience': experienceController.text,
          'qualifications': qualificationsController.text,
          'languages': languagesController.text,
          'registrationNo': registrationNoController.text,
          'workingDays': workingDays,
          'timeSlots': timeSlots,
          'ukey': currentUserId,
          'lastUpdated': DateTime.now().toString(),
        };

        await _database.child('doctorinfo').child(currentUserId!).set(userData);


        _showSuccessDialog();
      } catch (e) {
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red),
                  SizedBox(width: 8),
                  Text("Update Failed"),
                ],
              ),
              content: Text(e.toString()),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('OK'),
                ),
              ],
            );
          },
        );
      } finally {
        setState(() {
          isLoader = false;
        });
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Column(
            children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.green,
                  size: 48,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Success!',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: darkText,
                ),
              ),
            ],
          ),
          content: Text(
            'Your professional details have been updated successfully.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
          actions: [
            Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DoctorHome(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text('Go to Dashboard'),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    nameController.dispose();
    emailController.dispose();
    contactController.dispose();
    locationController.dispose();
    specialistController.dispose();
    hospitalController.dispose();
    timeAvailableController.dispose();
    feeController.dispose();
    aboutController.dispose();
    experienceController.dispose();
    qualificationsController.dispose();
    languagesController.dispose();
    registrationNoController.dispose();
    slotDurationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Stack(
          children: [

            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    backgroundColor,
                    Color(0xFFEFF3F6),
                  ],
                ),
              ),
            ),


            SafeArea(
              child: isLoadingData
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
                    ),
                    SizedBox(height: 20),
                    Text(
                      'Loading your profile...',
                      style: TextStyle(
                        color: darkText,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              )
                  : FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  children: [

                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primaryBlue, secondaryTeal],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(30),
                          bottomRight: Radius.circular(30),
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
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: IconButton(
                                  icon: Icon(Icons.arrow_back_rounded, color: Colors.white),
                                  onPressed: _onWillPop,
                                ),
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Update Profile',
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'Complete your professional details',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.white.withOpacity(0.9),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  Icons.medical_services_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),


                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [

                              _buildSectionHeader('Basic Information', Icons.person_outline_rounded),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: nameController,
                                label: 'Full Name',
                                icon: Icons.person_outline_rounded,
                                enabled: false,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: emailController,
                                label: 'Email Address',
                                icon: Icons.email_outlined,
                                enabled: false,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: contactController,
                                label: 'Contact Number',
                                icon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: locationController,
                                label: 'Clinic/Hospital Location',
                                icon: Icons.location_on_outlined,
                              ),

                              SizedBox(height: 24),


                              _buildSectionHeader('Professional Details', Icons.medical_services_outlined),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: specialistController,
                                label: 'Specialization',
                                icon: Icons.star_outline_rounded,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: qualificationsController,
                                label: 'Qualifications (e.g., MBBS, MD)',
                                icon: Icons.school_outlined,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: experienceController,
                                label: 'Years of Experience',
                                icon: Icons.timeline_outlined,
                                keyboardType: TextInputType.number,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: registrationNoController,
                                label: 'Medical Registration No.',
                                icon: Icons.badge_outlined,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: languagesController,
                                label: 'Languages Spoken',
                                icon: Icons.language_outlined,
                                hint: 'e.g., English, Tamil, Hindi',
                              ),

                              SizedBox(height: 24),


                              _buildSectionHeader('Practice Information', Icons.business_center_outlined),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: hospitalController,
                                label: 'Hospital/Clinic Name',
                                icon: Icons.local_hospital_outlined,
                              ),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: feeController,
                                label: 'Consultation Fee (₹)',
                                icon: Icons.currency_rupee_outlined,
                                keyboardType: TextInputType.number,
                              ),

                              SizedBox(height: 24),


                              _buildSectionHeader('Availability Schedule', Icons.access_time_rounded),
                              SizedBox(height: 16),


                              Container(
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Working Days',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: darkText,
                                      ),
                                    ),
                                    SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: weekDays.map((day) {
                                        bool isSelected = workingDays.contains(day);
                                        return FilterChip(
                                          label: Text(day),
                                          selected: isSelected,
                                          onSelected: (selected) {
                                            setState(() {
                                              if (selected) {
                                                workingDays.add(day);
                                              } else {
                                                workingDays.remove(day);
                                              }
                                            });
                                          },
                                          backgroundColor: Colors.grey[100],
                                          selectedColor: primaryBlue.withOpacity(0.1),
                                          checkmarkColor: primaryBlue,
                                          labelStyle: TextStyle(
                                            color: isSelected ? primaryBlue : Colors.grey[700],
                                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(30),
                                            side: BorderSide(
                                              color: isSelected ? primaryBlue : Colors.grey[300]!,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),

                              SizedBox(height: 16),


                              Container(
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.add_circle_outline_rounded,
                                            size: 20,
                                            color: primaryBlue),
                                        SizedBox(width: 8),
                                        Text(
                                          'Add Time Slots',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: darkText,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 16),

                                    Row(
                                      children: [
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => _selectTime(context, true),
                                            child: Container(
                                              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                                              decoration: BoxDecoration(
                                                color: Colors.grey[100],
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: slotStartTime != null ? primaryBlue : Colors.grey[300]!,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Start Time',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey[600],
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Icon(Icons.access_time_rounded,
                                                          size: 16,
                                                          color: primaryBlue),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        _formatTimeOfDay(slotStartTime),
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.w600,
                                                          color: slotStartTime != null ? darkText : Colors.grey[500],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(Icons.arrow_forward_rounded, color: Colors.grey[400], size: 18),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => _selectTime(context, false),
                                            child: Container(
                                              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                                              decoration: BoxDecoration(
                                                color: Colors.grey[100],
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: slotEndTime != null ? primaryBlue : Colors.grey[300]!,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'End Time',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey[600],
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Icon(Icons.access_time_rounded,
                                                          size: 16,
                                                          color: primaryBlue),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        _formatTimeOfDay(slotEndTime),
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.w600,
                                                          color: slotEndTime != null ? darkText : Colors.grey[500],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    SizedBox(height: 12),


                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: _addTimeSlot,
                                        icon: Icon(Icons.add_rounded),
                                        label: Text('Add Time Slot'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: primaryBlue,
                                          foregroundColor: Colors.white,
                                          padding: EdgeInsets.symmetric(vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                    ),

                                    if (timeSlots.isNotEmpty) ...[
                                      SizedBox(height: 16),
                                      Divider(),
                                      SizedBox(height: 8),


                                      Row(
                                        children: [
                                          Icon(Icons.schedule_rounded, size: 18, color: primaryBlue),
                                          SizedBox(width: 8),
                                          Text(
                                            'Your Time Slots (${timeSlots.length})',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: darkText,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 12),

                                      ListView.builder(
                                        shrinkWrap: true,
                                        physics: NeverScrollableScrollPhysics(),
                                        itemCount: timeSlots.length,
                                        itemBuilder: (context, index) {
                                          final slot = timeSlots[index];
                                          return Container(
                                            margin: EdgeInsets.only(bottom: 8),
                                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: primaryBlue.withOpacity(0.05),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: primaryBlue.withOpacity(0.2),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  padding: EdgeInsets.all(6),
                                                  decoration: BoxDecoration(
                                                    color: primaryBlue.withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                  child: Icon(
                                                    Icons.access_time_rounded,
                                                    size: 16,
                                                    color: primaryBlue,
                                                  ),
                                                ),
                                                SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        '${slot['startFormatted']} - ${slot['endFormatted']}',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.w600,
                                                          color: darkText,
                                                        ),
                                                      ),
                                                      Text(
                                                        'Duration: ${slot['durationText']}',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: primaryBlue,
                                                          fontWeight: FontWeight.w500,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: Icon(Icons.close_rounded,
                                                      color: Colors.red[400],
                                                      size: 20),
                                                  onPressed: () => _removeTimeSlot(slot['id']),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              SizedBox(height: 16),

                              _buildModernTextField(
                                controller: timeAvailableController,
                                label: 'Additional Availability Notes',
                                icon: Icons.note_alt_outlined,
                                maxLines: 2,
                                hint: 'e.g., Available on weekends, Emergency cases welcome',
                              ),

                              SizedBox(height: 24),


                              _buildSectionHeader('About You', Icons.info_outline_rounded),
                              SizedBox(height: 16),
                              _buildModernTextField(
                                controller: aboutController,
                                label: 'Professional Bio',
                                icon: Icons.description_outlined,
                                maxLines: 4,
                                hint: 'Tell patients about your expertise and approach...',
                              ),

                              SizedBox(height: 40),


                              Container(
                                width: double.infinity,
                                height: 60,
                                margin: EdgeInsets.only(bottom: 20),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [primaryBlue, secondaryTeal],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryBlue.withOpacity(0.3),
                                      blurRadius: 15,
                                      spreadRadius: 2,
                                      offset: Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: isLoader ? null : _submitForm,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                  child: isLoader
                                      ? CircularProgressIndicator(color: Colors.white)
                                      : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Update Profile',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Icon(Icons.save_rounded, color: Colors.white),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: primaryBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: primaryBlue, size: 20),
        ),
        SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: darkText,
          ),
        ),
      ],
    );
  }

  Widget _buildModernTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool enabled = true,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hint,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            spreadRadius: 2,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: TextStyle(
          color: enabled ? darkText : Colors.grey[500],
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: enabled ? Colors.white : Colors.grey[100],
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: primaryBlue,
              width: 1.5,
            ),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          labelText: label,
          labelStyle: TextStyle(
            color: enabled ? Colors.grey[500] : Colors.grey[400],
            fontSize: 15,
            fontWeight: FontWeight.w400,
          ),
          floatingLabelStyle: TextStyle(
            color: primaryBlue,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
          prefixIcon: Container(
            margin: EdgeInsets.all(12),
            padding: EdgeInsets.all(4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryBlue.withOpacity(0.1),
                  secondaryTeal.withOpacity(0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 20,
              color: enabled ? primaryBlue : Colors.grey[400],
            ),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: maxLines > 1 ? 16 : 18,
          ),
        ),
        validator: (value) {
          if (enabled && (value == null || value.isEmpty)) {
            return 'Please enter $label';
          }
          return null;
        },
      ),
    );
  }

  Future<bool> _onWillPop() async {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => DoctorHome(),
      ),
    );
    return false;
  }
}