(function () {
  'use strict';

  let _vapi = null;
  let _VapiClass = null;

  // Load SDK at script startup
  const _sdkPromise = import('https://esm.sh/@vapi-ai/web').then(function (m) {
    _VapiClass = m.default || m.Vapi || m;
    console.log('[Vapi] SDK ready', typeof _VapiClass);
  }).catch(function (e) {
    console.error('[Vapi] SDK load error:', e);
  });

  function cleanup() {
    _vapi = null;
  }

  window.VapiAgent = {

    start: async function (publicKey, assistantId, onState, onOrder) {
      await _sdkPromise;

      if (!_VapiClass) {
        console.error('[Vapi] SDK not available');
        onState('error');
        return;
      }

      try {
        _vapi = new _VapiClass(publicKey);
      } catch (e) {
        console.error('[Vapi] init error:', e);
        onState('error');
        return;
      }

      _vapi.on('call-start', function () {
        console.log('[Vapi] call started');
        onState('ringing');
      });

      _vapi.on('speech-start', function () {
        onState('transcribing');
      });

      _vapi.on('call-end', function () {
        console.log('[Vapi] call ended');
        onState('idle');
        cleanup();
      });

      _vapi.on('error', function (e) {
        console.error('[Vapi] error', e);
        onState('error');
        cleanup();
      });

      _vapi.on('message', function (msg) {
        console.log('[Vapi] message', msg.type);
        if (msg.type === 'tool-calls' && Array.isArray(msg.toolCallList) && msg.toolCallList.length > 0) {
          var toolCall = msg.toolCallList[0];
          try {
            var params = typeof toolCall.function.arguments === 'string'
              ? JSON.parse(toolCall.function.arguments)
              : toolCall.function.arguments;
            onOrder(JSON.stringify(params));
            onState('orderDetected');
            if (_vapi && typeof _vapi.send === 'function') {
              _vapi.send({
                type: 'tool-call-result',
                toolCallId: toolCall.id,
                result: 'Pedido registrado con éxito'
              });
            }
          } catch (e) {
            console.warn('[Vapi] tool call parse error', e);
          }
        }
      });

      try {
        await _vapi.start(assistantId);
      } catch (e) {
        console.error('[Vapi] start error:', e);
        onState('error');
        cleanup();
      }
    },

    stop: function () {
      if (_vapi) {
        _vapi.stop();
        cleanup();
      }
    }
  };
})();
