import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/ai_config.dart';
import '../../../core/models/order_model.dart';
import '../../../core/services/ai_call_service.dart';
import '../../../core/services/vapi_service.dart';
import '../../../core/services/restaurant_service.dart';
import '../../../core/services/ticket_service.dart';

const _orange = Color(0xFFFF6A00);
const _green  = Color(0xFF10B981);

final aiCallEnabledProvider = StateProvider<bool>((ref) => true);

// Vapi service (singleton per session)
final _vapiProvider = Provider<VapiService>((ref) {
  final svc = VapiService();
  ref.onDispose(svc.dispose);
  return svc;
});

// Unified stream providers — use Vapi if configured, else simulation
final _callStateProvider = StreamProvider<CallState>((ref) {
  if (AiConfig.isConfigured) {
    return ref.watch(_vapiProvider).callStateStream;
  }
  return ref.watch(aiCallServiceProvider).callStateStream;
});

final _detectedOrderProvider = StreamProvider<DetectedOrder?>((ref) {
  if (AiConfig.isConfigured) {
    return ref.watch(_vapiProvider).detectedOrderStream;
  }
  return ref.watch(aiCallServiceProvider).detectedOrderStream;
});

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callState    = ref.watch(_callStateProvider).valueOrNull ?? CallState.idle;
    final detectedOrder = ref.watch(_detectedOrderProvider).valueOrNull;
    final restaurantService = ref.read(restaurantServiceProvider);
    final theme        = Theme.of(context);
    final aiEnabled    = ref.watch(aiCallEnabledProvider);
    final menu         = restaurantService.currentMenu;
    final isReal       = AiConfig.isConfigured;

    void startCall() {
      if (isReal) {
        ref.read(_vapiProvider).startCall(AiConfig.vapiPublicKey, AiConfig.vapiAssistantId);
      } else {
        ref.read(aiCallServiceProvider).simulateIncomingCall(menu);
      }
    }

    void cancelCall() {
      if (isReal) {
        ref.read(_vapiProvider).stopCall();
      } else {
        ref.read(aiCallServiceProvider).dismissCall();
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Llamadas AI'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  aiEnabled ? 'Activo' : 'Inactivo',
                  style: TextStyle(
                    fontSize: 13,
                    color: aiEnabled ? _green : Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Switch(
                  value: aiEnabled,
                  activeColor: _green,
                  onChanged: (v) => ref.read(aiCallEnabledProvider.notifier).state = v,
                ),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 16),
            _CallStatusIcon(state: callState),
            const SizedBox(height: 24),

            // Mode badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: (isReal ? _green : _orange).withAlpha(20),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: (isReal ? _green : _orange).withAlpha(60)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isReal ? Icons.smart_toy_outlined : Icons.science_outlined,
                    size: 14,
                    color: isReal ? _green : _orange,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isReal ? 'Vapi.ai — Real' : 'Modo simulación',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isReal ? _green : _orange,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Text(
              switch (callState) {
                CallState.idle         => 'Listo para recibir llamadas',
                CallState.ringing      => 'Llamada entrante...',
                CallState.transcribing => 'IA escuchando el pedido...',
                CallState.orderDetected => '¡Pedido detectado!',
              },
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              switch (callState) {
                CallState.idle         => isReal
                    ? 'La IA responderá llamadas reales automáticamente'
                    : 'Pulsa el botón para simular una llamada con el menú actual',
                CallState.ringing      => 'Conectando con el cliente...',
                CallState.transcribing => 'Habla el cliente, la IA entiende y responde en español',
                CallState.orderDetected => 'Revisa y confirma el pedido para enviarlo a cocina',
              },
              style: const TextStyle(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // Detected order card
            if (callState == CallState.orderDetected && detectedOrder != null)
              _DetectedOrderCard(
                order: detectedOrder,
                onConfirm: () async {
                  final created = await restaurantService.createOrder(RestaurantOrder(
                    id: '',
                    customerName: detectedOrder.customerName,
                    phoneNumber: detectedOrder.phoneNumber,
                    deliveryAddress: detectedOrder.deliveryAddress,
                    items: detectedOrder.items,
                    status: OrderStatus.pending,
                    createdAt: DateTime.now(),
                    fromAiCall: true,
                    paymentType: detectedOrder.paymentType,
                  ));
                  if (isReal) {
                    ref.read(_vapiProvider).stopCall();
                  } else {
                    ref.read(aiCallServiceProvider).dismissCall();
                  }
                  await TicketService().printOrderTickets(created);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Row(children: [
                          Icon(Icons.check_circle, color: Colors.white),
                          SizedBox(width: 10),
                          Expanded(child: Text(
                            'Pedido enviado · 2 tiquets impresos · Repartidor notificado',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          )),
                        ]),
                        backgroundColor: _green,
                        duration: Duration(seconds: 4),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                onDismiss: cancelCall,
              ),

            const Spacer(),

            // Disabled state
            if (!aiEnabled)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.withAlpha(40)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.phone_disabled_outlined, color: Colors.grey),
                    SizedBox(width: 12),
                    Expanded(child: Text(
                      'Las llamadas AI están desactivadas.\nActívalas con el botón de arriba.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    )),
                  ],
                ),
              ),

            // Not configured warning
            if (aiEnabled && !isReal)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _orange.withAlpha(15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _orange.withAlpha(60)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: _orange, size: 18),
                    SizedBox(width: 10),
                    Expanded(child: Text(
                      'Configura tu Public Key y Assistant ID de Vapi.ai en ai_config.dart para activar llamadas reales.',
                      style: TextStyle(fontSize: 12, color: _orange),
                    )),
                  ],
                ),
              ),

            // Start button
            if (aiEnabled && callState == CallState.idle)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startCall,
                  icon: Icon(isReal ? Icons.mic_rounded : Icons.phone_in_talk_rounded),
                  label: Text(isReal ? 'Iniciar llamada AI real' : 'Simular llamada AI'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: isReal ? _green : _orange,
                  ),
                ),
              ),

            // Cancel button
            if (callState != CallState.idle && callState != CallState.orderDetected)
              TextButton(
                onPressed: cancelCall,
                child: const Text('Cancelar llamada'),
              ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ── Widgets ────────────────────────────────────────────────────────────────────

class _CallStatusIcon extends StatelessWidget {
  final CallState state;
  const _CallStatusIcon({required this.state});

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (state) {
      CallState.idle         => (Icons.phone_outlined,         Colors.grey),
      CallState.ringing      => (Icons.phone_in_talk_rounded,  _orange),
      CallState.transcribing => (Icons.mic_rounded,            Colors.purple),
      CallState.orderDetected => (Icons.check_circle_rounded,  _green),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 120, height: 120,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 56, color: color),
    );
  }
}

class _DetectedOrderCard extends StatelessWidget {
  final DetectedOrder order;
  final Future<void> Function() onConfirm;
  final VoidCallback onDismiss;

  const _DetectedOrderCard({
    required this.order,
    required this.onConfirm,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.person_outline, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text(order.customerName, style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              Text(order.phoneNumber, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Expanded(child: Text(
                order.deliveryAddress,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
                overflow: TextOverflow.ellipsis,
              )),
            ]),
            const Divider(height: 20),
            ...order.items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Text('${item.quantity}x',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _orange)),
                const SizedBox(width: 8),
                Expanded(child: Text(item.name)),
                Text('${(item.price * item.quantity).toStringAsFixed(2)}€',
                  style: const TextStyle(color: Colors.grey)),
              ]),
            )),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('${order.total.toStringAsFixed(2)}€',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _orange)),
              ],
            ),
            const SizedBox(height: 8),
            Row(children: [
              Icon(
                order.paymentType == PaymentType.card
                    ? Icons.credit_card_outlined
                    : order.paymentType == PaymentType.bizum
                        ? Icons.phone_android_outlined
                        : Icons.payments_outlined,
                size: 16, color: Colors.grey,
              ),
              const SizedBox(width: 6),
              Text(
                order.paymentType == PaymentType.card ? 'Tarjeta'
                    : order.paymentType == PaymentType.bizum ? 'Bizum'
                    : 'Efectivo',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: onDismiss, child: const Text('Rechazar'),
              )),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: FilledButton.icon(
                onPressed: onConfirm,
                icon: const Icon(Icons.check),
                label: const Text('Confirmar pedido'),
              )),
            ]),
          ],
        ),
      ),
    );
  }
}
