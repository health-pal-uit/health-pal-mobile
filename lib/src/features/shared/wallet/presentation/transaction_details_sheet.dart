import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/transaction_model.dart';

Future<void> showWalletTransactionDetails(
  BuildContext context,
  TransactionModel transaction, {
  bool expert = false,
}) {
  final isCredit = transaction.type == 'credit';
  final isSuccess = transaction.status == 'success';
  final amountColor =
      isSuccess ? (isCredit ? Colors.green : Colors.red) : Colors.grey;
  final statusColor = isSuccess ? Colors.green : Colors.red;
  final hash = transaction.txHash;
  final description =
      transaction.note ??
      (expert
          ? (isCredit ? 'Consultation Earnings' : 'Withdrawal')
          : 'No description');

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder:
        (sheetContext) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                Icon(
                  isSuccess ? Icons.check_circle : Icons.error,
                  color: statusColor,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  '${isCredit ? '+' : '-'}${transaction.amount} ${expert ? 'T' : 'HPT'}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: amountColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isSuccess ? 'Transaction Successful' : 'Transaction Failed',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Divider(height: 32),
                _DetailRow(
                  'Time',
                  DateFormat(
                    'dd/MM/yyyy HH:mm:ss',
                  ).format(transaction.createdAt),
                ),
                _DetailRow('Description', description),
                _DetailRow(
                  'Transaction Type',
                  isCredit
                      ? 'Received Tokens'
                      : (expert ? 'Withdrawn Tokens' : 'Paid Tokens'),
                ),
                if (hash != null && hash.isNotEmpty) ...[
                  const Divider(height: 32),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Blockchain Tx Hash',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              hash.length > 10
                                  ? '${hash.substring(0, 6)}...${hash.substring(hash.length - 4)}'
                                  : hash,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copy transaction hash',
                              icon: const Icon(
                                Icons.copy,
                                size: 16,
                                color: Colors.blue,
                              ),
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: hash),
                                );
                                if (sheetContext.mounted) {
                                  ScaffoldMessenger.of(
                                    sheetContext,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text('Hash copied!'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openReceipt(sheetContext, hash),
                      icon: const Icon(Icons.open_in_browser),
                      label: const Text(
                        'View on Etherscan',
                        textAlign: TextAlign.center,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
  );
}

Future<void> _openReceipt(BuildContext context, String hash) async {
  final uri = Uri.https('sepolia.etherscan.io', '/tx/$hash');
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } on PlatformException {
    // Show the same fallback when Android cannot open a browser.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not open Etherscan. You can copy the transaction hash.',
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(label, style: const TextStyle(color: Colors.grey)),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}
