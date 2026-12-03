import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:leaves/src/models/leave_balance.dart';
import 'package:leaves/src/models/leave_request.dart';
import 'package:leaves/src/providers/leave_provider.dart';
import 'package:leaves/src/ui/widgets/leave_balance_banner.dart';
import 'package:leaves/src/ui/widgets/leave_date_selectors.dart';
import 'package:leaves/src/ui/widgets/leave_half_day_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class LeaveRequestPage extends StatefulWidget {
  const LeaveRequestPage({super.key, this.initialLeaveTypeFid});

  final int? initialLeaveTypeFid;

  @override
  State<LeaveRequestPage> createState() => _LeaveRequestPageState();
}

class _LeaveRequestPageState extends State<LeaveRequestPage> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  LeaveBalance? _selectedLeaveType;
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();
  bool _isHalfDay = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<LeaveProvider>();
      if (provider.leaveBalances.isEmpty) {
        provider.fetchLeaveBalances();
      }
    });
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  LeaveBalance? _resolveSelectedLeaveType(List<LeaveBalance> balances) {
    if (balances.isEmpty) return null;

    if (_selectedLeaveType != null) {
      final matching = balances.where(
        (b) => b.leavetypeFid == _selectedLeaveType!.leavetypeFid,
      );
      if (matching.isNotEmpty) return matching.first;
    }

    if (widget.initialLeaveTypeFid != null) {
      final found = balances.where(
        (b) => b.leavetypeFid == widget.initialLeaveTypeFid,
      );
      if (found.isNotEmpty) return found.first;
    }

    final accessible = balances.where((b) => b.isEmpAccess).toList();
    if (accessible.isNotEmpty) return accessible.first;
    return balances.first;
  }

  double get _calculatedDays {
    if (_isHalfDay) return 0.5;
    if (_toDate.isBefore(_fromDate)) return 0;
    return (_toDate.difference(_fromDate).inDays + 1).toDouble();
  }

  String get _formattedDays {
    final days = _calculatedDays;
    if (days == days.roundToDouble()) {
      return days.toInt().toString();
    }
    return days.toString();
  }

  Future<void> _selectFromDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 2),
    );
    if (picked != null) {
      setState(() {
        _fromDate = picked;
        if (_toDate.isBefore(_fromDate) || _isHalfDay) {
          _toDate = _fromDate;
        }
      });
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    if (_isHalfDay) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate.isBefore(_fromDate) ? _fromDate : _toDate,
      firstDate: _fromDate,
      lastDate: DateTime(DateTime.now().year + 2),
    );
    if (picked != null) {
      setState(() => _toDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    final selectedType =
        _selectedLeaveType ??
        _resolveSelectedLeaveType(context.read<LeaveProvider>().leaveBalances);
    if (selectedType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a leave category.')),
      );
      return;
    }

    final currentUser = context.read<AuthProvider>().user;
    final empId = currentUser?.id ?? 0;
    if (empId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User session not found. Please log in again.'),
        ),
      );
      return;
    }

    final payload = LeaveRequestPayload(
      leavetypeFid: selectedType.leavetypeFid,
      leavetype: selectedType.leavetype,
      leavebalance: selectedType.balanceLeave,
      employeeId: 241,
      fromdate: (_fromDate).toApiDate(),
      todate: (_isHalfDay ? _fromDate : _toDate).toApiDate(),
      noofdays: _isHalfDay ? 1 : (_toDate.difference(_fromDate).inDays + 1),
      reason: _reasonController.text.trim(),
      halfday: _isHalfDay,
      createdby: 241,
    );

    final provider = context.read<LeaveProvider>();
    final success = await provider.submitLeaveRequest(payload);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Leave request submitted successfully!'),
          backgroundColor: Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } else {
      final error = provider.errorMessage ?? 'Failed to submit leave request.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Leave Request')),
      body: Consumer<LeaveProvider>(
        builder: (context, provider, _) {
          final balances = provider.leaveBalances;
          if (balances.isNotEmpty) {
            _selectedLeaveType = _resolveSelectedLeaveType(balances);
          }

          if (provider.loading && balances.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Loading leave quotas...',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Leave Type Selector Card
                  _buildSectionTitle('Leave Category'),
                  const SizedBox(height: 8),
                  _buildLeaveTypeDropdown(balances),
                  const SizedBox(height: 16),

                  // Balance Overview Banner
                  if (_selectedLeaveType != null) ...[
                    LeaveBalanceBanner(
                      leave: _selectedLeaveType!,
                      calculatedDays: _calculatedDays,
                      formattedDays: _formattedDays,
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Date Selection Section
                  _buildSectionTitle('Dates & Duration'),
                  const SizedBox(height: 8),
                  LeaveDateSelectors(
                    selectFromDate: _selectFromDate,
                    fromDate: _fromDate,
                    isHalfDay: _isHalfDay,
                    selectToDate: _selectToDate,
                    toDate: _toDate,
                  ),
                  const SizedBox(height: 12),

                  // Half Day Switch Card
                  LeaveHalfDayToggle(
                    isHalfDay: _isHalfDay,
                    onChanged: (val) {
                      setState(() {
                        _isHalfDay = val;
                        if (_isHalfDay) {
                          _toDate = _fromDate;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 20),

                  // Reason Field
                  _buildSectionTitle('Reason for Leave'),
                  const SizedBox(height: 8),
                  _buildReasonField(),
                  const SizedBox(height: 28),

                  // Submit Button
                  _buildSubmitButton(provider),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFF0F172A),
      ),
    );
  }

  Widget _buildLeaveTypeDropdown(List<LeaveBalance> balances) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<LeaveBalance>(
          isExpanded: true,
          value: _selectedLeaveType,
          hint: const Text(
            'Select Leave Type',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
          ),
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          items: balances.map((item) {
            return DropdownMenuItem<LeaveBalance>(
              value: item,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.leavetype,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${item.balanceLeave}d left',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedLeaveType = val);
            }
          },
        ),
      ),
    );
  }

  Widget _buildReasonField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextFormField(
        controller: _reasonController,
        maxLines: 4,
        style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
        decoration: const InputDecoration(
          hintText: 'Enter specific reason for taking leave...',
          hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          contentPadding: EdgeInsets.all(14),
          border: InputBorder.none,
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Please enter a reason for this leave request.';
          }
          if (value.trim().length < 3) {
            return 'Reason should be at least 3 characters.';
          }
          return null;
        },
      ),
    );
  }

  Widget _buildSubmitButton(LeaveProvider provider) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0284C7),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 1,
        ),
        onPressed: provider.submitting ? null : _handleSubmit,
        child: provider.submitting
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.send_rounded, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Submit Request ($_formattedDays ${_calculatedDays == 1 ? "Day" : "Days"})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
