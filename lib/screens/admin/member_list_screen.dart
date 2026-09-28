import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pill_badge.dart';
import 'add_staff_screen.dart';

class MemberListScreen extends StatefulWidget {
  const MemberListScreen({super.key});

  @override
  State<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends State<MemberListScreen> {
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _filteredMembers = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchMembers();
    _searchController.addListener(_filterMembers);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchMembers() async {
    setState(() => _isLoading = true);
    try {
      final data = await supabase
          .from('profiles')
          .select('id, full_name, student_id, phone, email, role')
          .neq('role', 'admin')
          .order('full_name');
      setState(() {
        _members = List<Map<String, dynamic>>.from(data);
        _filteredMembers = _members;
      });
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterMembers() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredMembers = query.isEmpty
          ? _members
          : _members.where((m) {
              final name = (m['full_name'] ?? '').toString().toLowerCase();
              final id = (m['student_id'] ?? '').toString().toLowerCase();
              final email = (m['email'] ?? '').toString().toLowerCase();
              return name.contains(query) ||
                  id.contains(query) ||
                  email.contains(query);
            }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Members')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name, ID, or email',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? ListView.builder(
                    itemCount: 6,
                    itemBuilder: (context, index) => const ListRowShimmer(),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchMembers,
                    child: _filteredMembers.isEmpty
                        ? EmptyState(
                            message: _members.isEmpty
                                ? 'No members found.'
                                : 'No members match your search.',
                            fallbackIcon: Icons.people_outline,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                            itemCount: _filteredMembers.length,
                            itemBuilder: (context, index) {
                              final member = _filteredMembers[index];
                              final role = member['role'] ?? 'member';
                              final isAdmin = role == 'admin';
                              final isStaff = role == 'staff';

                              final roleColor = isAdmin
                                  ? Colors.purple
                                  : (isStaff ? Colors.orange : AppColors.navy);
                              final roleBg = isAdmin
                                  ? Colors.purple[50]!
                                  : (isStaff
                                        ? Colors.orange[50]!
                                        : const Color(0xFFE8ECF3));
                              final roleLabel = isAdmin
                                  ? 'Admin'
                                  : (isStaff ? 'Staff' : 'Student');

                              final name = member['full_name'] ?? '(no name)';
                              final initial = name.isNotEmpty
                                  ? name[0].toUpperCase()
                                  : '?';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.cardBorder,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: roleBg,
                                      child: Text(
                                        initial,
                                        style: TextStyle(
                                          color: roleColor,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  name,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              PillBadge(
                                                label: roleLabel,
                                                textColor: roleColor,
                                                backgroundColor: roleBg,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          if (!isStaff && !isAdmin) ...[
                                            _InfoRow(
                                              icon: Icons.badge_outlined,
                                              text:
                                                  'ID: ${member['student_id'] ?? '-'}',
                                            ),
                                            const SizedBox(height: 3),
                                          ],
                                          _InfoRow(
                                            icon: Icons.mail_outline,
                                            text: member['email'] ?? '-',
                                          ),
                                          if (member['phone'] != null &&
                                              member['phone']
                                                  .toString()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            _InfoRow(
                                              icon: Icons.phone_outlined,
                                              text: member['phone'],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddStaffScreen()),
          );
          if (result == true) _fetchMembers();
        },
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Staff/Member'),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: Colors.grey[500]),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
