class AiConfig {
  // ── Vapi.ai ────────────────────────────────────────────────────────────────
  // 1. Create account at vapi.ai
  // 2. Dashboard → Assistants → New Assistant
  //    Add tool named "place_order" with parameters:
  //      customer_name (string), phone (string),
  //      delivery_address (string), items (array of {name, quantity, price})
  // 3. Dashboard → Account → copy Public Key below
  // 4. Copy Assistant ID below

  static const String vapiPublicKey   = 'YOUR_VAPI_PUBLIC_KEY';
  static const String vapiAssistantId = 'YOUR_VAPI_ASSISTANT_ID';

  static bool get isConfigured =>
      vapiPublicKey != 'YOUR_VAPI_PUBLIC_KEY' && vapiPublicKey.isNotEmpty;
}
