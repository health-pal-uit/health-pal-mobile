import 'package:da1/src/features/shared/wallet/data/transaction_model.dart';
import 'package:da1/src/features/shared/wallet/presentation/transaction_details_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const hash =
    '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const launcher = MethodChannel('plugins.flutter.io/url_launcher');

Future<void> openSheet(
  WidgetTester tester, {
  required bool expert,
  String? txHash,
}) async {
  tester.view.physicalSize = const Size(320, 440);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final transaction = TransactionModel(
    id: 'fixture',
    type: 'credit',
    amount: 1,
    status: 'success',
    txHash: txHash,
    createdAt: DateTime(2026, 12, 5),
  );
  await tester.pumpWidget(
    MaterialApp(
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
      home: Scaffold(
        body: Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => showWalletTransactionDetails(
                      context,
                      transaction,
                      expert: expert,
                    ),
                child: const Text('Open receipt'),
              ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open receipt'));
  await tester.pumpAndSettle();
}

void main() {
  for (final expert in [false, true]) {
    testWidgets(
      '${expert ? 'Expert' : 'User'} can reach and open the receipt on a short screen',
      (tester) async {
        final calls = <MethodCall>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(launcher, (call) async {
          calls.add(call);
          return call.method == 'launch';
        });
        addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));

        await openSheet(tester, expert: expert, txHash: hash);
        expect(find.text(expert ? '+1 T' : '+1 HPT'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final button = find.text('View on Etherscan');
        expect(button.hitTestable(), findsNothing);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(calls.single.method, 'launch');
        expect(
          calls.single.arguments['url'],
          'https://sepolia.etherscan.io/tx/$hash',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('An off-chain credit has no explorer action', (tester) async {
    await openSheet(tester, expert: false);
    expect(find.text('Transaction Successful'), findsOneWidget);
    expect(find.text('View on Etherscan'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
