import 'package:flutter/material.dart';

import '../models/send_queue_item.dart';
import '../theme/app_theme.dart';

/// A single row on the Home screen: checkbox + client name/phone, and,
/// only when selected, an inline amount `TextField`. Built as a
/// `StatefulWidget` wrapping a `TextEditingController` so the cursor
/// position and IME state survive rebuilds triggered by unrelated queue
/// changes elsewhere in the list.
class ClientSelectionTile extends StatefulWidget {
  final SendQueueItem item;
  final ValueChanged<bool> onSelectionChanged;
  final ValueChanged<String> onAmountChanged;

  const ClientSelectionTile({
    super.key,
    required this.item,
    required this.onSelectionChanged,
    required this.onAmountChanged,
  });

  @override
  State<ClientSelectionTile> createState() => _ClientSelectionTileState();
}

class _ClientSelectionTileState extends State<ClientSelectionTile> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.amountText);
  }

  @override
  void didUpdateWidget(covariant ClientSelectionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the controller in sync if amount was changed externally (e.g.
    // queue reset after a send), without clobbering active user typing.
    if (widget.item.amountText != _controller.text &&
        widget.item.amountText.isEmpty) {
      _controller.text = widget.item.amountText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hasInvalidAmount =
        item.isSelected && item.amountText.isNotEmpty && item.parsedAmount == null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isSelected ? AppTheme.primary.withValues(alpha: 0.4) : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: item.isSelected,
            onChanged: (checked) => widget.onSelectionChanged(checked ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.client.name,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.client.phoneNumber,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (item.isSelected) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  hintText: '0.00',
                  prefixText: r'$ ',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  errorText: hasInvalidAmount ? 'Invalid' : null,
                ),
                onChanged: widget.onAmountChanged,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
