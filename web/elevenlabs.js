(function () {
  'use strict';

  let ws = null;
  let audioCtx = null;
  let mediaStream = null;
  let processor = null;
  let scheduledUntil = 0;
  let stateCallback = null;
  let orderCallback = null;
  let conversationReady = false;

  // ── Audio playback ─────────────────────────────────────────────────────────
  function enqueueAudio(base64) {
    if (!audioCtx) return;
    if (audioCtx.state === 'suspended') audioCtx.resume();
    try {
      const binary = atob(base64);
      const bytes = new Uint8Array(binary.length);
      for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);

      // ElevenLabs sends raw PCM16 LE mono at 16 kHz — not MP3
      const pcm16 = new Int16Array(bytes.buffer);
      const audioBuffer = audioCtx.createBuffer(1, pcm16.length, 16000);
      const ch = audioBuffer.getChannelData(0);
      for (let i = 0; i < pcm16.length; i++) ch[i] = pcm16[i] / 32768.0;

      const src = audioCtx.createBufferSource();
      src.buffer = audioBuffer;
      src.connect(audioCtx.destination);
      const start = Math.max(audioCtx.currentTime + 0.05, scheduledUntil);
      src.start(start);
      scheduledUntil = start + audioBuffer.duration;
    } catch (e) {
      console.warn('[ElevenLabs] audio error:', e);
    }
  }

  function stopAudio() {
    scheduledUntil = 0;
    if (audioCtx) {
      audioCtx.close().catch(() => {});
      audioCtx = null;
    }
  }

  // ── Mic input ──────────────────────────────────────────────────────────────
  function setupMic() {
    const source = audioCtx.createMediaStreamSource(mediaStream);
    processor = audioCtx.createScriptProcessor(4096, 1, 1);
    const ratio = audioCtx.sampleRate / 16000;

    processor.onaudioprocess = function (e) {
      if (!ws || ws.readyState !== WebSocket.OPEN || !conversationReady) return;
      const input = e.inputBuffer.getChannelData(0);

      let samples = input;
      if (ratio !== 1) {
        const newLen = Math.round(input.length / ratio);
        const resampled = new Float32Array(newLen);
        for (let i = 0; i < newLen; i++) {
          resampled[i] = input[Math.round(i * ratio)];
        }
        samples = resampled;
      }

      const pcm = new Int16Array(samples.length);
      for (let i = 0; i < samples.length; i++) {
        pcm[i] = Math.max(-32768, Math.min(32767, samples[i] * 32768));
      }
      const b64 = btoa(String.fromCharCode.apply(null, new Uint8Array(pcm.buffer)));
      ws.send(JSON.stringify({ user_audio_chunk: b64 }));
    };

    source.connect(processor);
    processor.connect(audioCtx.destination);
  }

  // ── Cleanup ────────────────────────────────────────────────────────────────
  function cleanup() {
    conversationReady = false;
    if (processor) { processor.disconnect(); processor = null; }
    if (mediaStream) { mediaStream.getTracks().forEach(function (t) { t.stop(); }); mediaStream = null; }
    stopAudio();
    ws = null;
    scheduledUntil = 0;
  }

  // ── Public API ─────────────────────────────────────────────────────────────
  window.ElevenLabsAgent = {

    start: async function (agentId, restaurantName, menuJson, onState, onOrder) {
      stateCallback = onState;
      orderCallback = onOrder;

      // Create AudioContext FIRST (user gesture is still active here)
      try {
        audioCtx = new (window.AudioContext || window.webkitAudioContext)({ sampleRate: 16000 });
      } catch (e) {
        audioCtx = new (window.AudioContext || window.webkitAudioContext)();
      }
      await audioCtx.resume();

      try {
        mediaStream = await navigator.mediaDevices.getUserMedia({
          audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true }
        });
      } catch (e) {
        onState('error_mic');
        return;
      }

      const url = 'wss://api.elevenlabs.io/v1/convai/conversation?agent_id=' + agentId;
      ws = new WebSocket(url);

      ws.onopen = function () {
        // ElevenLabs sends conversation_initiation_metadata first; we respond to that.
        // Also set up mic immediately so we don't miss early audio.
        setupMic();
        onState('ringing');
        console.log('[ElevenLabs] WebSocket open, waiting for server initiation...');
      };

      ws.onmessage = function (event) {
        let msg;
        try { msg = JSON.parse(event.data); } catch (e) { return; }

        console.log('[ElevenLabs] msg:', msg.type, msg);

        switch (msg.type) {
          // Server sends this first — we reply to start the conversation
          case 'conversation_initiation_metadata':
            ws.send(JSON.stringify({ type: 'conversation_initiation_client_data' }));
            conversationReady = true;
            console.log('[ElevenLabs] conversation ready, audio sending enabled');
            break;

          case 'audio':
            console.log('[ElevenLabs] audio keys:', Object.keys(msg));
            if (msg.audio_event && msg.audio_event.audio_base_64) {
              enqueueAudio(msg.audio_event.audio_base_64);
            } else if (msg.audio && msg.audio.chunk) {
              enqueueAudio(msg.audio.chunk);
            } else {
              console.warn('[ElevenLabs] unknown audio structure:', JSON.stringify(msg).slice(0, 200));
            }
            onState('transcribing');
            break;

          case 'agent_response':
          case 'user_transcript':
            // informational — no action needed
            break;

          case 'client_tool_call':
            var params = msg.client_tool_call.parameters || {};
            ws.send(JSON.stringify({
              type: 'client_tool_result',
              tool_call_id: msg.client_tool_call.tool_call_id,
              result: 'Pedido registrado',
              is_error: false
            }));
            onOrder(JSON.stringify(params));
            onState('orderDetected');
            break;

          case 'ping':
            ws.send(JSON.stringify({ type: 'pong', event_id: msg.ping_event.event_id }));
            break;

          case 'interruption':
            stopAudio();
            if (audioCtx) {
              audioCtx = new (window.AudioContext || window.webkitAudioContext)({ sampleRate: audioCtx.sampleRate });
            }
            break;
        }
      };

      ws.onclose = function (e) {
        console.log('[ElevenLabs] closed', e.code, e.reason);
        onState('idle');
        cleanup();
      };
      ws.onerror = function (e) {
        console.warn('[ElevenLabs] error', e);
        onState('error');
        cleanup();
      };
    },

    stop: function () {
      if (ws && ws.readyState === WebSocket.OPEN) ws.close();
      cleanup();
    }
  };
})();
