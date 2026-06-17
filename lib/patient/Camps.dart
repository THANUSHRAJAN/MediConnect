import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class PatientCampsPage extends StatefulWidget {
  @override
  _PatientCampsPageState createState() => _PatientCampsPageState();
}

class _PatientCampsPageState extends State<PatientCampsPage> with TickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  late TabController _tabController;
  late AnimationController _animationController;

  List<Map<String, dynamic>> _upcomingCamps = [];
  List<Map<String, dynamic>> _ongoingCamps = [];
  List<Map<String, dynamic>> _pastCamps = [];

  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedCity = 'All';
  List<String> _availableCities = [];

  final Color primaryColor = Color(0xFF2A6EBB);
  final Color secondaryColor = Color(0xFF4ECDC4);
  final Color accentColor = Color(0xFFA8E6CF);
  final Color backgroundColor = Color(0xFFF8FAFC);
  final Color textColor = Color(0xFF1A365D);

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);
    _animationController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _animationController.forward();

    _fetchAllCamps();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchAllCamps() async {
    setState(() {
      _isLoading = true;
    });

    try {
      DatabaseEvent campsEvent = await _database.child('medical_camps').once();

      if (campsEvent.snapshot.value != null) {
        Map<String, dynamic> campsMap = Map<String, dynamic>.from(campsEvent.snapshot.value as Map);
        List<Map<String, dynamic>> allCamps = [];

        campsMap.forEach((key, value) {
          Map<String, dynamic> camp = Map<String, dynamic>.from(value as Map);
          camp['campId'] = key;
          allCamps.add(camp);
        });

        // Categorize camps based on status
        DateTime now = DateTime.now();

        List<Map<String, dynamic>> upcoming = [];
        List<Map<String, dynamic>> ongoing = [];
        List<Map<String, dynamic>> past = [];

        for (var camp in allCamps) {
          try {
            DateTime startDate = DateTime.parse(camp['startDate']);
            DateTime endDate = DateTime.parse(camp['endDate']);

            if (now.isBefore(startDate)) {
              camp['campStatus'] = 'upcoming';
              upcoming.add(camp);
            } else if (now.isAfter(endDate)) {
              camp['campStatus'] = 'completed';
              past.add(camp);
            } else {
              camp['campStatus'] = 'ongoing';
              ongoing.add(camp);
            }
          } catch (e) {
            // If date parsing fails, add to upcoming as default
            camp['campStatus'] = 'upcoming';
            upcoming.add(camp);
          }
        }

        // Sort by date
        upcoming.sort((a, b) {
          DateTime dateA = DateTime.parse(a['startDate'] ?? '2100-01-01');
          DateTime dateB = DateTime.parse(b['startDate'] ?? '2100-01-01');
          return dateA.compareTo(dateB);
        });

        ongoing.sort((a, b) {
          DateTime dateA = DateTime.parse(a['startDate'] ?? '2100-01-01');
          DateTime dateB = DateTime.parse(b['startDate'] ?? '2100-01-01');
          return dateA.compareTo(dateB);
        });

        past.sort((a, b) {
          DateTime dateA = DateTime.parse(a['startDate'] ?? '2000-01-01');
          DateTime dateB = DateTime.parse(b['startDate'] ?? '2000-01-01');
          return dateB.compareTo(dateA); // Latest past first
        });

        // Get unique cities for filter
        Set<String> cities = {};
        for (var camp in allCamps) {
          if (camp['city'] != null && camp['city'].toString().isNotEmpty) {
            cities.add(camp['city']);
          }
        }

        setState(() {
          _upcomingCamps = upcoming;
          _ongoingCamps = ongoing;
          _pastCamps = past;
          _availableCities = ['All', ...cities.toList()];
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching camps: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filteredUpcomingCamps {
    return _filterCamps(_upcomingCamps);
  }

  List<Map<String, dynamic>> get _filteredOngoingCamps {
    return _filterCamps(_ongoingCamps);
  }

  List<Map<String, dynamic>> get _filteredPastCamps {
    return _filterCamps(_pastCamps);
  }

  List<Map<String, dynamic>> _filterCamps(List<Map<String, dynamic>> camps) {
    return camps.where((camp) {
      // City filter
      bool matchesCity = _selectedCity == 'All' || camp['city'] == _selectedCity;

      // Search query filter
      bool matchesSearch = _searchQuery.isEmpty ||
          (camp['campName']?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false) ||
          (camp['location']?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false) ||
          (camp['doctorName']?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);

      return matchesCity && matchesSearch;
    }).toList();
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Medical Camps',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: primaryColor,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: Icon(Icons.upcoming),
              text: 'Upcoming (${_filteredUpcomingCamps.length})',
            ),
            Tab(
              icon: Icon(Icons.play_circle),
              text: 'Ongoing (${_filteredOngoingCamps.length})',
            ),
            Tab(
              icon: Icon(Icons.history),
              text: 'Past (${_filteredPastCamps.length})',
            ),
          ],
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withOpacity(0.7),
        ),
      ),
      body: Column(
        children: [
          // Search and Filter Bar
          Container(
            padding: EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                // Search Field
                Container(
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search camps by name or location...',
                      prefixIcon: Icon(Icons.search, color: primaryColor),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                SizedBox(height: 12),

                // City Filter
                Row(
                  children: [
                    Icon(Icons.location_on, color: primaryColor, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedCity,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: backgroundColor,
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                        items: _availableCities.map((city) {
                          return DropdownMenuItem(
                            value: city,
                            child: Text(city),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedCity = value!;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Tab Content
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: primaryColor))
                : TabBarView(
              controller: _tabController,
              children: [
                _buildCampsList(_filteredUpcomingCamps, 'upcoming'),
                _buildCampsList(_filteredOngoingCamps, 'ongoing'),
                _buildCampsList(_filteredPastCamps, 'past'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampsList(List<Map<String, dynamic>> camps, String type) {
    if (camps.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'upcoming' ? Icons.upcoming :
              type == 'ongoing' ? Icons.play_circle : Icons.history,
              size: 80,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16),
            Text(
              type == 'upcoming' ? 'No upcoming camps' :
              type == 'ongoing' ? 'No ongoing camps' : 'No past camps',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 8),
            Text(
              type == 'upcoming' ? 'Check back later for new camps' :
              type == 'ongoing' ? 'No active camps at the moment' : 'No camp history available',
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
      itemCount: camps.length,
      itemBuilder: (context, index) {
        final camp = camps[index];
        return _buildCampCard(camp, type);
      },
    );
  }

  Widget _buildCampCard(Map<String, dynamic> camp, String type) {
    DateTime startDate = DateTime.parse(camp['startDate']);
    DateTime endDate = DateTime.parse(camp['endDate']);

    int registeredCount = camp['registeredPatients'] ?? 0;
    int maxPatients = camp['maxPatients'] ?? 100;
    double progress = registeredCount / maxPatients;

    Color statusColor = type == 'upcoming' ? Colors.blue :
    type == 'ongoing' ? Colors.green : Colors.grey;

    return Container(
      margin: EdgeInsets.only(bottom: 16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Camp Header
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryColor.withOpacity(0.1), secondaryColor.withOpacity(0.05)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.medical_services,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        camp['campName'] ?? 'Medical Camp',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.person, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 4),
                          Text(
                            camp['doctorName'] ?? 'Organized by Hospital',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    type.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Location
                Row(
                  children: [
                    Icon(Icons.location_on, size: 16, color: primaryColor),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${camp['location'] ?? 'Location not specified'}, ${camp['city'] ?? ''}',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),

                // Date and Time
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 4),
                          Text(
                            DateFormat('dd MMM').format(startDate),
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 4),
                          Text(
                            '${camp['startTime']} - ${camp['endTime']}',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),


                if (camp['description'] != null && camp['description'].toString().isNotEmpty) ...[
                  SizedBox(height: 12),
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      camp['description'],
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                ],

                SizedBox(height: 12),

                // Specializations
                if (camp['specializations'] != null && (camp['specializations'] as List).isNotEmpty)
                  Wrap(
                    spacing: 4,
                    children: (camp['specializations'] as List).take(3).map((spec) {
                      return Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          spec.toString(),
                          style: TextStyle(
                            fontSize: 10,
                            color: primaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                SizedBox(height: 16),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showCampDetails(camp),
                        icon: Icon(Icons.info, size: 16),
                        label: Text('Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,
                          side: BorderSide(color: primaryColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 10),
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
    );
  }

  void _showCampDetails(Map<String, dynamic> camp) {
    DateTime startDate = DateTime.parse(camp['startDate']);
    DateTime endDate = DateTime.parse(camp['endDate']);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.medical_services,
                        color: primaryColor,
                        size: 28,
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            camp['campName'] ?? 'Medical Camp',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            camp['doctorName'] ?? 'Organized by Hospital',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Date and Location
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.calendar_today, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Camp Duration',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        '${DateFormat('dd MMMM yyyy').format(startDate)} - ${DateFormat('dd MMMM yyyy').format(endDate)}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.access_time, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Timing',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        '${camp['startTime']} - ${camp['endTime']}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.location_on, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Location',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        '${camp['location'] ?? 'N/A'}, ${camp['city'] ?? ''}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                      if (camp['address'] != null)
                                        Text(
                                          camp['address'],
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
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

                      SizedBox(height: 16),

                      // Contact Information
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contact Information',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.phone, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Contact Number',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () async {
                                          final Uri launchUri = Uri(
                                            scheme: 'tel',
                                            path: camp['contactNumber'] ?? '',
                                          );
                                          if (await canLaunchUrl(launchUri)) {
                                            await launchUrl(launchUri);
                                          }
                                        },
                                        child: Text(
                                          camp['contactNumber'] ?? 'Not available',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: primaryColor,
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.person, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Organized by',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        camp['doctorName'] ?? 'Hospital',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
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

                      SizedBox(height: 16),

                      // Description
                      if (camp['description'] != null && camp['description'].toString().isNotEmpty)
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'About the Camp',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                camp['description'],
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[700],
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                      SizedBox(height: 16),

                      // Specializations
                      if (camp['specializations'] != null && (camp['specializations'] as List).isNotEmpty)
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Specializations Available',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: (camp['specializations'] as List).map((spec) {
                                  return Container(
                                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: accentColor.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      spec.toString(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: primaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),

                      SizedBox(height: 16),

                      // Facilities
                      if (camp['facilities'] != null && (camp['facilities'] as List).isNotEmpty)
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Facilities Provided',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: (camp['facilities'] as List).map((facility) {
                                  return Container(
                                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: secondaryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      facility.toString(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: secondaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}