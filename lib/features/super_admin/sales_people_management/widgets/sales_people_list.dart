import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trax_admin_portal/features/super_admin/sales_people_management/controllers/sales_people_management_controller.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/models/user_model.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/app_font_weight.dart';
import 'sales_person_list_item.dart';

/// List widget displaying all sales people
class SalesPeopleList extends StatefulWidget {
  final List<UserModel> salesPeople;
  final Function(BuildContext, UserModel) onEdit;
  final Function(BuildContext, UserModel) onDelete;
  final Function(BuildContext, UserModel)? onResendEmail;
  final SalesPeopleManagementController controller;

  const SalesPeopleList({
    super.key,
    required this.salesPeople,
    required this.onEdit,
    required this.onDelete,
    this.onResendEmail,
    required this.controller,
  });

  @override
  State<SalesPeopleList> createState() => _SalesPeopleListState();
}

class _SalesPeopleListState extends State<SalesPeopleList> {
  final TextEditingController _searchController = TextEditingController();
  String _sortBy = 'name';
  bool _ascending = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<UserModel> _visibleSalesPeople() {
    final query = _searchController.text.trim().toLowerCase();

    final filtered = widget.salesPeople.where((person) {
      if (query.isEmpty) return true;
      return person.name.toLowerCase().contains(query) ||
          person.email.toLowerCase().contains(query) ||
          (person.refCode ?? '').toLowerCase().contains(query) ||
          (person.city ?? '').toLowerCase().contains(query) ||
          (person.state ?? '').toLowerCase().contains(query) ||
          (person.country ?? '').toLowerCase().contains(query);
    }).toList();

    int compare(UserModel a, UserModel b) {
      switch (_sortBy) {
        case 'email':
          return a.email.toLowerCase().compareTo(b.email.toLowerCase());
        case 'status':
          final left = a.isDisabled ? 1 : 0;
          final right = b.isDisabled ? 1 : 0;
          return left.compareTo(right);
        case 'refCode':
          return (a.refCode ?? '').toLowerCase().compareTo(
                (b.refCode ?? '').toLowerCase(),
              );
        case 'name':
        default:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    }

    filtered.sort(compare);
    if (!_ascending) {
      return filtered.reversed.toList();
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = ScreenSize.isPhone(context);
    final isTablet = ScreenSize.isTablet(context);
    final visibleSalesPeople = _visibleSalesPeople();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildTopBanner(visibleSalesPeople.length),
          _buildControls(context, isPhone),
          if (!isPhone)
            _buildHeaderRow(isTablet)
          else
            const SizedBox(height: 8),
          Expanded(
            child: isPhone
                ? _buildMobileList(visibleSalesPeople)
                : _buildDesktopTable(visibleSalesPeople),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBanner(int visibleCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.primary,
            AppColors.primaryAccent,
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.group_outlined,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sales People Directory',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white,
                fontWeight: AppFontWeight.semiBold,
                letterSpacing: 0.2,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$visibleCount visible',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(BuildContext context, bool isPhone) {
    final sortDropdown = SizedBox(
      width: isPhone ? double.infinity : 170,
      child: DropdownButtonFormField<String>(
        initialValue: _sortBy,
        isExpanded: true,
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.surfaceCard,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.borderSubtle),
          ),
        ),
        selectedItemBuilder: (context) => const [
          Text(
            'Sort: Name',
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Sort: Email',
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Sort: Ref Code',
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Sort: Status',
            overflow: TextOverflow.ellipsis,
          ),
        ],
        items: const [
          DropdownMenuItem(value: 'name', child: Text('Sort by Name')),
          DropdownMenuItem(value: 'email', child: Text('Sort by Email')),
          DropdownMenuItem(value: 'refCode', child: Text('Sort by Ref Code')),
          DropdownMenuItem(value: 'status', child: Text('Sort by Status')),
        ],
        onChanged: (value) {
          if (value == null) return;
          setState(() => _sortBy = value);
        },
      ),
    );

    final searchField = TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Search by name, email, ref code, location',
        prefixIcon: Icon(Icons.search_rounded, color: AppColors.textMuted),
        filled: true,
        fillColor: AppColors.surfaceCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
    );

    final directionToggle = IconButton(
      onPressed: () => setState(() => _ascending = !_ascending),
      tooltip: _ascending ? 'Ascending' : 'Descending',
      icon: Icon(
        _ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
        size: 18,
        color: AppColors.primary,
      ),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.primary.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useCompactLayout = isPhone || constraints.maxWidth < 820;

          if (useCompactLayout) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                searchField,
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: sortDropdown),
                    const SizedBox(width: 8),
                    directionToggle,
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 12),
              sortDropdown,
              const SizedBox(width: 8),
              directionToggle,
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderRow(bool isTablet) {
    final textStyle = TextStyle(
      fontSize: 12,
      fontWeight: AppFontWeight.semiBold,
      color: AppColors.textMuted,
      letterSpacing: 0.2,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: isTablet
          ? Row(
              children: [
                Expanded(
                    flex: 3, child: Text('Name / Email', style: textStyle)),
                Expanded(flex: 2, child: Text('Reference', style: textStyle)),
                Expanded(flex: 2, child: Text('Status', style: textStyle)),
                const SizedBox(width: 92),
              ],
            )
          : Row(
              children: [
                Expanded(flex: 2, child: Text('Full Name', style: textStyle)),
                Expanded(flex: 2, child: Text('Email', style: textStyle)),
                Expanded(flex: 1, child: Text('Reference', style: textStyle)),
                Expanded(flex: 2, child: Text('Location', style: textStyle)),
                Expanded(flex: 1, child: Text('Status', style: textStyle)),
                const SizedBox(width: 118),
              ],
            ),
    );
  }

  Widget _buildMobileList(List<UserModel> rows) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final salesPerson = rows[index];
        return Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: SalesPersonListItem(
            salesPerson: salesPerson,
            controller: widget.controller,
            onEdit: () => widget.onEdit(context, salesPerson),
            onDelete: () => widget.onDelete(context, salesPerson),
            onResendEmail: widget.onResendEmail != null
                ? () => widget.onResendEmail!(context, salesPerson)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildDesktopTable(List<UserModel> rows) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTableTheme(
                data: DataTableThemeData(
                  horizontalMargin: 16,
                  columnSpacing: 24,
                  headingRowHeight: 0,
                  dividerThickness: 0.8,
                  dataTextStyle: TextStyle(
                    fontSize: 13,
                    color: AppColors.primary,
                    fontWeight: AppFontWeight.medium,
                  ),
                ),
                child: DataTable(
                  columns: const [
                    DataColumn(label: SizedBox.shrink()),
                    DataColumn(label: SizedBox.shrink()),
                    DataColumn(label: SizedBox.shrink()),
                    DataColumn(label: SizedBox.shrink()),
                    DataColumn(label: SizedBox.shrink()),
                    DataColumn(label: SizedBox.shrink()),
                  ],
                  rows: List.generate(rows.length, (index) {
                    final salesPerson = rows[index];
                    final rowColor = index.isEven
                        ? AppColors.white
                        : AppColors.surfaceCard.withValues(alpha: 0.6);

                    return DataRow(
                      color: WidgetStateProperty.all(rowColor),
                      cells: [
                        DataCell(_nameCell(salesPerson)),
                        DataCell(_emailCell(salesPerson)),
                        DataCell(_refCodeCell(salesPerson)),
                        DataCell(_locationCell(salesPerson)),
                        DataCell(_statusBadge(salesPerson.isDisabled)),
                        DataCell(_actionCell(context, salesPerson)),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _nameCell(UserModel salesPerson) {
    return SizedBox(
      width: 220,
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            child: Text(
              salesPerson.name.isNotEmpty
                  ? salesPerson.name[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: AppFontWeight.semiBold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              salesPerson.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 13,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emailCell(UserModel salesPerson) {
    return SizedBox(
      width: 220,
      child: Row(
        children: [
          Expanded(
            child: Text(
              salesPerson.email,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: salesPerson.email));
              widget.controller.copyEmail(salesPerson.email);
            },
            icon:
                Icon(Icons.copy_rounded, size: 15, color: AppColors.textMuted),
            tooltip: 'Copy email',
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            padding: EdgeInsets.zero,
            splashRadius: 16,
          ),
        ],
      ),
    );
  }

  Widget _refCodeCell(UserModel salesPerson) {
    final refCode = (salesPerson.refCode ?? '').trim();
    final hasRef = refCode.isNotEmpty;

    return SizedBox(
      width: 130,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: hasRef
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          hasRef ? refCode : 'N/A',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: AppFontWeight.semiBold,
            color: hasRef ? AppColors.primary : AppColors.textMuted,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _locationCell(UserModel salesPerson) {
    final parts = <String>[];
    if ((salesPerson.city ?? '').isNotEmpty) parts.add(salesPerson.city!);
    if ((salesPerson.state ?? '').isNotEmpty) parts.add(salesPerson.state!);
    if ((salesPerson.country ?? '').isNotEmpty) parts.add(salesPerson.country!);

    final location = parts.isEmpty ? 'No location' : parts.join(', ');

    return SizedBox(
      width: 220,
      child: Text(
        location,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppColors.secondary,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _statusBadge(bool isDisabled) {
    final active = !isDisabled;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? Colors.green.shade100 : Colors.orange.shade100,
        ),
      ),
      child: Text(
        active ? 'Active' : 'Disabled',
        style: TextStyle(
          fontSize: 11,
          fontWeight: AppFontWeight.semiBold,
          color: active ? Colors.green.shade700 : Colors.orange.shade700,
        ),
      ),
    );
  }

  Widget _actionCell(BuildContext context, UserModel salesPerson) {
    return SizedBox(
      width: 120,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _actionIcon(
            icon: Icons.edit_outlined,
            color: AppColors.primary,
            tooltip: 'Edit',
            onTap: () => widget.onEdit(context, salesPerson),
          ),
          const SizedBox(width: 6),
          _actionIcon(
            icon: Icons.email_outlined,
            color: Colors.orange.shade700,
            tooltip: 'Resend email',
            onTap: widget.onResendEmail != null
                ? () => widget.onResendEmail!(context, salesPerson)
                : null,
          ),
          const SizedBox(width: 6),
          _actionIcon(
            icon: Icons.delete_outline,
            color: Colors.red.shade500,
            tooltip: 'Delete',
            onTap: () => widget.onDelete(context, salesPerson),
          ),
        ],
      ),
    );
  }

  Widget _actionIcon({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withValues(alpha: onTap == null ? 0.06 : 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? AppColors.textMuted : color,
          ),
        ),
      ),
    );
  }
}
