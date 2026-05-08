class AiConfig {
  // ── Vapi.ai ────────────────────────────────────────────────────────────────
  // 1. Create account at vapi.ai
  // 2. Dashboard → Assistants → New Assistant
  //    Add tool named "place_order" with parameters:
  //      customer_name (string), phone (string),
  //      delivery_address (string), items (array of {name, quantity, price})
  // 3. Dashboard → Account → copy Public Key below
  // 4. Copy Assistant ID below

  static const String vapiPublicKey   = '62d413e5-f32d-4cfa-8ff0-e19314abfeae';
  static const String vapiAssistantId = 'f2ae4ef2-310b-4a2c-a4cb-9385d2990547';

  static bool get isConfigured =>
      vapiPublicKey != 'YOUR_VAPI_PUBLIC_KEY' && vapiPublicKey.isNotEmpty;
}
