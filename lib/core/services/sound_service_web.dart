// ignore: avoid_web_libraries_in_flutter
import 'dart:js' as js;

class SoundService {
  // Kitchen bell — played when a new order arrives at the restaurant
  static void playNewOrder() => _play('''
    function b(f,t,d,v){
      var o=c.createOscillator(),g=c.createGain();
      o.connect(g);g.connect(c.destination);
      o.type='triangle';o.frequency.value=f;
      g.gain.setValueAtTime(v,c.currentTime+t);
      g.gain.exponentialRampToValueAtTime(0.001,c.currentTime+t+d);
      o.start(c.currentTime+t);o.stop(c.currentTime+t+d+0.02);
    }
    b(1047,0,0.18,0.5);
    b(1319,0.2,0.18,0.5);
    b(1568,0.4,0.35,0.5);
    b(1319,0.76,0.18,0.3);
    b(1047,0.95,0.4,0.4);
  ''');

  // Short confirm — played when order marked as ready
  static void playReady() => _play('''
    function b(f,t,d){
      var o=c.createOscillator(),g=c.createGain();
      o.connect(g);g.connect(c.destination);
      o.type='sine';o.frequency.value=f;
      g.gain.setValueAtTime(0.35,c.currentTime+t);
      g.gain.exponentialRampToValueAtTime(0.001,c.currentTime+t+d);
      o.start(c.currentTime+t);o.stop(c.currentTime+t+d+0.02);
    }
    b(880,0,0.1);b(1100,0.12,0.2);
  ''');

  static void _play(String tones) {
    js.context.callMethod('eval', ['''
      try {
        var c=new(window.AudioContext||window.webkitAudioContext)();
        $tones
      } catch(e){}
    ''']);
  }
}
