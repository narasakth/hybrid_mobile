import 'package:flutter/material.dart';
import '../repositories/contact_repository.dart';
import '../models/contact.dart';
import '../services/company_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = ContactRepository(); // เรียกใช้ Repository
  final _companyService = CompanyService(); // Initialize Company Service
  List<Contact> contacts = [];
  List<Contact> filteredContacts = []; // รายชื่อที่กรองแล้ว
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initializeAndSync(); // Auto-sync เมื่อเปิดแอป
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Auto-sync เมื่อเปิดแอปใหม่
  Future<void> _initializeAndSync() async {
    setState(() => _isLoading = true);
    
    // โหลดข้อมูล Local ก่อนเพื่อให้แสดงผลเร็ว
    await _refreshList();
    
    // Auto-import: ดึง API ทุกครั้งที่เปิดแอป จนกว่าจะครบ 10 คน
    await _autoImportIfNeeded();
    
    // จากนั้น Sync ข้อมูลอัตโนมัติ
    try {
      await _repository.syncData();
      await _refreshList(); // โหลดใหม่หลัง Sync
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ซิงค์ข้อมูลสำเร็จ'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Auto-sync failed: $e');
    }
    
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  // Auto-import: ดึง API ทุกครั้งที่เปิดแอป จนกว่าจะครบ 10 คน
  Future<void> _autoImportIfNeeded() async {
    // Get current contacts count
    final currentContacts = await _repository.getAllContacts();
    
    // If less than 10 contacts, auto-import from API
    if (currentContacts.length < 10) {
      final importedCount = await _importContacts(showSnackbar: false);
      
      if (mounted && importedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('นำเข้ารายชื่ออัตโนมัติ $importedCount คน'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.blue,
          ),
        );
      }
    }
  }

  // Challenge C: Pull-to-refresh also imports new contacts from API
  Future<void> _onRefresh() async {
    // First sync existing data
    await _repository.syncData();
    
    // Then check for new contacts from API (with deduplication)
    try {
      final result = await _importContacts(showSnackbar: false);
      await _refreshList();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('รีเฟรชสำเร็จ${result > 0 ? ' (เพิ่ม $result รายชื่อใหม่)' : ''}'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      await _refreshList();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('รีเฟรชข้อมูลสำเร็จ'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  Future<void> _refreshList() async {
    final data = await _repository.getAllContacts();
    setState(() {
      contacts = data;
      _filterContacts(); // กรองข้อมูลหลังโหลดใหม่
    });
  }

  // ฟังก์ชันกรองรายชื่อตามคำค้นหา
  void _filterContacts() {
    if (_searchQuery.isEmpty) {
      filteredContacts = List.from(contacts);
    } else {
      filteredContacts = contacts.where((contact) {
        final nameLower = contact.name.toLowerCase();
        final phoneLower = contact.phoneNumber.toLowerCase();
        final queryLower = _searchQuery.toLowerCase();
        return nameLower.contains(queryLower) || phoneLower.contains(queryLower);
      }).toList();
    }
  }

  // ฟังก์ชันลบรายชื่อพร้อม Confirmation Dialog
  Future<bool> _confirmDelete(Contact contact) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ยืนยันการลบ'),
        content: Text('คุณต้องการลบ "${contact.name}" ใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('ลบ'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ฟังก์ชันลบรายชื่อ
  Future<void> _deleteContact(Contact contact) async {
    await _repository.deleteContact(contact);
    _refreshList();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ลบ "${contact.name}" แล้ว'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Challenge A: ฟังก์ชันนำเข้ารายชื่อจาก Company Directory (พร้อม Deduplication)
  Future<int> _importContacts({bool showSnackbar = true}) async {
    int importedCount = 0;
    
    try {
      // Show loading indicator
      if (showSnackbar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Downloading company directory...')),
        );
      }

      // A. Fetch from API
      List<Contact> newContacts = await _companyService.fetchCompanyContacts();

      // B. Get current contacts for deduplication check
      final currentContacts = await _repository.getAllContacts();

      // C. Save to Repository with Deduplication
      for (var newContact in newContacts) {
        // Check if contact with same name already exists
        bool exists = currentContacts.any(
          (c) => c.name.toLowerCase() == newContact.name.toLowerCase()
        );
        
        if (!exists) {
          await _repository.addContact(newContact);
          importedCount++;
        }
      }

      // D. Refresh UI
      await _refreshList();
      
      // E. Sync to Firebase after import
      if (importedCount > 0) {
        try {
          await _repository.syncData();
          await _refreshList(); // Refresh again to update sync status icons
        } catch (e) {
          print('Sync after import failed: $e');
        }
      }
      
      if (showSnackbar && mounted) {
        if (importedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Imported $importedCount new contacts!')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No new contacts to import (all already exist)')),
          );
        }
      }

    } catch (e) {
      if (showSnackbar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
    
    return importedCount;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline-First Contact'),
        actions: [
          // ปุ่ม Import Company Directory
          IconButton(
            icon: const Icon(Icons.cloud_download),
            tooltip: 'Import Company Directory',
            onPressed: _importContacts,
          ),
          // ปุ่ม Sync Manual
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Syncing data...')),
              );
              await _repository.syncData();
              _refreshList(); // โหลดข้อมูลใหม่เพื่ออัปเดตสถานะไอคอน
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          )
        ],
      ),
      body: Column(
        children: [
          // ส่วนค้นหา
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'ค้นหาชื่อหรือเบอร์โทร...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                            _filterContacts();
                          });
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                  _filterContacts();
                });
              },
            ),
          ),
          // แสดงจำนวนผลลัพธ์
          if (_searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'พบ ${filteredContacts.length} รายการ',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          // รายการรายชื่อ
          Expanded(
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              child: filteredContacts.isEmpty
                  ? ListView(
                      // ใช้ ListView เปล่าเพื่อให้ pull-to-refresh ทำงานได้แม้ไม่มีข้อมูล
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_isLoading)
                                  const CircularProgressIndicator()
                                else ...[
                                  Icon(
                                    _searchQuery.isEmpty ? Icons.contacts : Icons.search_off,
                                    size: 64,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _searchQuery.isEmpty
                                        ? 'ยังไม่มีรายชื่อ\nดึงลงเพื่อรีเฟรช'
                                        : 'ไม่พบผลลัพธ์สำหรับ "$_searchQuery"',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filteredContacts.length,
                      itemBuilder: (ctx, index) {
                        final contact = filteredContacts[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          child: Dismissible(
                            key: ValueKey(contact.id ?? 'contact_$index'),
                            direction: DismissDirection.endToStart,
                            dismissThresholds: const {
                              DismissDirection.endToStart: 0.3,
                            },
                            background: Container(
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    'ลบ',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.delete, color: Colors.white),
                                ],
                              ),
                            ),
                            confirmDismiss: (direction) => _confirmDelete(contact),
                            onDismissed: (direction) => _deleteContact(contact),
                            child: Card(
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.blue.shade100,
                                  backgroundImage: contact.avatarUrl != null
                                      ? NetworkImage(contact.avatarUrl!)
                                      : null,
                                  child: contact.avatarUrl == null
                                      ? Text(
                                          contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?',
                                          style: TextStyle(color: Colors.blue.shade800),
                                        )
                                      : null,
                                ),
                                title: Text(contact.name),
                                subtitle: Text(contact.phoneNumber),
                                trailing: Icon(
                                  Icons.cloud_done,
                                  color: contact.isSynced == 1 ? Colors.green : Colors.grey,
                                  size: 20,
                                ),
                                onTap: () {
                                  Navigator.pushNamed(context, '/view_person', arguments: contact)
                                      .then((_) => _refreshList());
                                },
                                onLongPress: () async {
                                  // กดค้างเพื่อลบ
                                  final confirmed = await _confirmDelete(contact);
                                  if (confirmed) {
                                    _deleteContact(contact);
                                  }
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.pushNamed(context, '/add_person')
              .then((_) => _refreshList());
        },
      ),
    );
  }
}