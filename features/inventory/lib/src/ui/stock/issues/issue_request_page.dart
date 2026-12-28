import 'dart:async';

import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/shared/widgets/person_search_field.dart';
import 'package:inventory/src/ui/stock/issues/widgets/assign_requested_asset.dart';
import 'package:inventory/src/ui/stock/issues/widgets/issue_approvers.dart';
import 'package:inventory/src/ui/stock/issues/widgets/issue_history.dart';
import 'package:inventory/src/ui/stock/issues/widgets/issue_request_widgets.dart';
import 'package:inventory/src/ui/stock/shared/stock_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One issue request (FRS 10.8): approve / reject, and issue stock.
class IssueRequestPage extends StatefulWidget {
  const IssueRequestPage({
    required this.requestId,
    this.approvalOnly = false,
    super.key,
  });

  final String requestId;

  /// Opened by an approver: no issuing or closing, which is the store's job.
  final bool approvalOnly;

  @override
  State<IssueRequestPage> createState() => _IssueRequestPageState();
}

class _IssueRequestPageState extends State<IssueRequestPage> {
  InventoryIssueRequest? _request;
  var _loading = true;
  var _busy = false;
  String? _loadError;

  var _approved = <TextEditingController>[];
  var _issueNow = <TextEditingController>[];
  var _issueKey = newRequestId();

  /// Bumped by every load, so the issues already made are read again.
  var _version = 0;
  var _approverRoles = <int, List<RoleUser>>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final controller in [..._approved, ..._issueNow]) {
      controller.dispose();
    }
  }

  Future<void> _load() async {
    final stockProvider = context.read<StockProvider>();
    final inventoryProvider = context.read<InventoryProvider>();
    if (inventoryProvider.stores.isEmpty) await inventoryProvider.loadMasters();
    final request = await stockProvider.loadRequest(widget.requestId);
    if (!mounted) return;
    if (request == null) {
      return setState(() {
        _loading = false;
        _loadError = stockProvider.errorMessage ?? 'Request not found';
      });
    }
    final replaced = [..._approved, ..._issueNow];
    setState(() {
      _request = request;
      _version++;
      _loading = false;
      _loadError = null;
      _approved = [
        for (final line in request.lineItems)
          TextEditingController(text: line.requested.toQuantityText()),
      ];
      _issueNow = [
        for (final line in request.lineItems)
          TextEditingController(
            text: line.remaining.clamp(0, double.infinity).toQuantityText(),
          ),
      ];
    });
    unawaited(_loadApproverNames(request));
    // Disposed after the rebuild, so no field still points at them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in replaced) {
        controller.dispose();
      }
    });
  }

  /// Fills in approver names after the request is already on screen.
  Future<void> _loadApproverNames(InventoryIssueRequest request) async {
    final category = context.read<InventoryProvider>().category(
      request.categoryId,
    );
    if (category == null) return;
    final byRole = await loadApproverRoles(
      context.read<AuthProvider>(),
      category.approvers,
    );
    if (mounted) setState(() => _approverRoles = byRole);
  }

  List<(String, String)> _approval(
    InventoryIssueRequest request,
    String currentUserId,
  ) {
    final approvalBy = request.approvalBy;
    if (approvalBy != null) {
      final verb = request.status == 'rejected' ? 'Rejected' : 'Approved';
      return [
        (
          '$verb by',
          approvalBy == currentUserId
              ? 'You'
              : personName(approvalBy, _approverRoles),
        ),
        if (request.approvalAt case final at?)
          ('$verb on', at.toIndianTime().toNumericDate()),
      ];
    }
    final category = context.read<InventoryProvider>().category(
      request.categoryId,
    );
    if (!request.isPending || category == null) return const [];
    return [
      (
        'Can approve',
        approverList(category.approvers, _approverRoles, request.createdBy),
      ),
    ];
  }

  double _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim()) ?? -1;

  /// Runs [action]; on success reloads the request so every section shows the new state.
  Future<void> _run(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final succeeded = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (succeeded) await _load();
  }

  Future<void> _approve(InventoryIssueRequest request) async {
    var total = 0.0;
    for (final (index, line) in request.lineItems.indexed) {
      final quantity = _number(_approved[index]);
      final name = context.read<StockProvider>().itemName(line.itemId);
      if (quantity < 0) {
        return showMessage(context, 'Enter a quantity for $name');
      }
      if (quantity > line.requested) {
        return showMessage(
          context,
          '$name: cannot approve more than the requested '
          '${line.requested.toQuantityText()}',
        );
      }
      total += quantity;
    }
    if (total <= 0) {
      return showMessage(
        context,
        'Nothing approved. Reject the request instead.',
      );
    }
    await _run(
      () => stockSubmit(
        context,
        (stockProvider) => stockProvider.act('inventory-issueRequest-decide', {
          'id': request.id,
          'decision': 'approve',
          'lineItems': [
            for (final (index, _) in request.lineItems.indexed)
              {'index': index, 'quantityApproved': _number(_approved[index])},
          ],
        }),
        close: false,
        done: 'Request approved',
      ),
    );
  }

  Future<void> _reject(InventoryIssueRequest request) async {
    final reason = await askReason(context);
    if (reason == null || !mounted) return;
    await _run(
      () => stockSubmit(
        context,
        (stockProvider) => stockProvider.act('inventory-issueRequest-decide', {
          'id': request.id,
          'decision': 'reject',
          'comment': reason,
        }),
        close: false,
        done: 'Request rejected',
      ),
    );
  }

  Future<void> _end(
    InventoryIssueRequest request, {
    required bool cancel,
  }) async {
    final reason = await askReason(
      context,
      title: cancel ? 'Cancel request' : 'Close request',
      action: cancel ? 'Cancel request' : 'Close request',
    );
    if (reason == null || !mounted) return;
    await _run(
      () => stockSubmit(
        context,
        (stockProvider) => stockProvider.act(
          cancel
              ? 'inventory-issueRequest-cancel'
              : 'inventory-issueRequest-close',
          {'id': request.id, 'reason': reason},
        ),
        close: false,
        done: cancel ? 'Request cancelled' : 'Request closed',
      ),
    );
  }

  Future<void> _issue(InventoryIssueRequest request) async {
    final recipientId = int.tryParse(request.createdBy);
    if (recipientId == null) {
      return showMessage(
        context,
        'Could not find the person who made this request.',
      );
    }
    final lineItems = <Map<String, Object?>>[];
    for (final (index, line) in request.lineItems.indexed) {
      final remaining = line.remaining;
      if (remaining <= 0 || _isAsset(line.itemId)) continue;
      final quantity = _number(_issueNow[index]);
      if (quantity < 0 || quantity > remaining) {
        final name = context.read<StockProvider>().itemName(line.itemId);
        return showMessage(
          context,
          '$name: enter 0 to ${remaining.toQuantityText()}',
        );
      }
      if (quantity > 0) {
        lineItems.add({
          'itemId': line.itemId,
          'variantId': ?line.variantId,
          'quantity': quantity,
        });
      }
    }
    if (lineItems.isEmpty) {
      return showMessage(context, 'Enter a quantity to issue');
    }
    await _run(() async {
      final succeeded = await stockSubmit(
        context,
        (stockProvider) => stockProvider.act('inventory-issue-create', {
          'issueRequestId': request.id,
          'recipient': {'type': 'staff', 'personErpId': recipientId},
          'lineItems': lineItems,
        }, requestId: _issueKey),
        close: false,
        done: 'Stock issued',
      );
      // A request can be issued in several parts; each part needs its own key.
      if (succeeded) _issueKey = newRequestId();
      return succeeded;
    });
  }

  /// Pending, someone else's, and the user is an approver of its category.
  bool _canDecide(InventoryIssueRequest request) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final roleIds = context.read<AuthProvider>().roleIds;
    return request.isPending &&
        request.createdBy != uid &&
        (context
                .read<InventoryProvider>()
                .category(request.categoryId)
                ?.canApprove(uid, roleIds) ??
            false);
  }

  String _nextStep(InventoryIssueRequest request, String requester) =>
      switch (request.status) {
        'pending' when _canDecide(request) =>
          'Check the quantities, then approve or reject.',
        'pending' => 'Waiting for an approver.',
        'approved' || 'partially_issued' when widget.approvalOnly =>
          'Approved. The store will issue the items.',
        'approved' => 'Approved. Issue the stock to $requester.',
        'partially_issued' =>
          'Partly issued. Issue the rest to $requester, or close the request.',
        'issued' => 'All approved stock has been issued.',
        'rejected' => 'This request was rejected.',
        'cancelled' => 'This request was cancelled.',
        'closed' => 'This request is closed.',
        _ => humanizeStatus(request.status),
      };

  bool _isAsset(String itemId) =>
      context.read<StockProvider>().items[itemId]?.tracking == Tracking.asset;

  bool _canIssue(InventoryIssueRequest request) =>
      !widget.approvalOnly && request.isIssuable;

  Widget? _actionBar(InventoryIssueRequest request) {
    if (_canDecide(request)) {
      return _ActionBar(
        children: [
          IcueButton(
            label: 'Reject',
            onPressed: _busy ? null : () => _reject(request),
            variant: IcueButtonVariant.destructive,
          ),
          IcueButton(
            label: 'Approve',
            onPressed: _busy ? null : () => _approve(request),
          ),
        ],
      );
    }
    // Asset lines have their own button.
    if (_canIssue(request) &&
        request.lineItems.any(
          (line) => line.remaining > 0 && !_isAsset(line.itemId),
        )) {
      return _ActionBar(
        children: [
          IcueButton(
            label: 'Issue stock',
            onPressed: _busy ? null : () => _issue(request),
            leadingIcon: Icons.outbox_rounded,
          ),
        ],
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final stockProvider = context.watch<StockProvider>();
    final inventoryProvider = context.watch<InventoryProvider>();
    final request = _request;

    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (request == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError ?? 'Request not found'),
              const SizedBox(height: 12),
              IcueButton(
                label: 'Try again',
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                variant: IcueButtonVariant.ghost,
              ),
            ],
          ),
        ),
      );
    } else {
      final requesterId = int.tryParse(request.createdBy);
      final requester = request.requesterName?.isNotEmpty == true
          ? request.requesterName!
          : requesterId == null
          ? request.createdBy
          : staffDisplayName(requesterId);
      final summary = IssueSummary(
        request: request,
        nextStep: _nextStep(request, requester),
      );
      final details = IssueDetails(
        request: request,
        requester: requester,
        storeName:
            inventoryProvider.storeName(request.storeId) ?? request.storeId,
        categoryName: inventoryProvider.category(request.categoryId)?.name,
        approval: _approval(request, stockProvider.uid),
      );
      final items = IssueItems(
        request: request,
        itemName: stockProvider.itemName,
        unitOf: (id) => stockProvider.items[id]?.stockUnit ?? '',
        approvedControllers: _canDecide(request) ? _approved : null,
        issueControllers: _canIssue(request) ? _issueNow : null,
        isAsset: _isAsset,
        onAssign: _busy
            ? null
            : (line) =>
                  _run(() => assignRequestedAsset(context, request, line)),
      );
      final history = widget.approvalOnly || request.isPending
          ? null
          : IssueHistory(request, key: ValueKey(_version));
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.all(context.isWide ? 24 : 16),
          children: [
            LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth >= IcueBreakpoints.wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(children: [summary, items, ?history]),
                        ),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: details),
                      ],
                    )
                  : Column(children: [summary, items, ?history, details]),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Issue request'),
        actions: [
          if (request != null &&
              request.isPending &&
              request.createdBy == stockProvider.uid)
            IcueButton(
              label: 'Cancel request',
              onPressed: _busy ? null : () => _end(request, cancel: true),
              variant: IcueButtonVariant.ghost,
            ),
          if (request != null && _canIssue(request))
            IcueButton(
              label: 'Close request',
              onPressed: _busy ? null : () => _end(request, cancel: false),
              variant: IcueButtonVariant.ghost,
            ),
        ],
      ),
      body: body,
      bottomNavigationBar: request == null ? null : _actionBar(request),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 8,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: 12),
            Expanded(child: child),
          ],
        ],
      ),
    ),
  );
}
