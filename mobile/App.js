import { useCallback, useEffect } from 'react';
import { View, StyleSheet } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import { WebView } from 'react-native-webview';
import * as Haptics from 'expo-haptics';
import gameHtml from './game-html';
import * as GameCenter from './modules/tidebreaker-gamecenter';

// The whole game is bundled as one offline HTML page and run full-screen in a WebView.
export default function App() {
  // Game Center is switched off for version 1.0 (the leaderboard returns in an update).
  const GAME_CENTER_ON = false;
  useEffect(() => {
    if (GAME_CENTER_ON) GameCenter.authenticate();
  }, []);

  const onMessage = useCallback((event) => {
    try {
      const msg = JSON.parse(event.nativeEvent.data);
      if (msg.type.startsWith('gc-') && !GAME_CENTER_ON) return;
      if (msg.type === 'gc-login') GameCenter.authenticate();
      else if (msg.type === 'gc-score') GameCenter.submitScore(msg.leaderboard, msg.score);
      else if (msg.type === 'gc-show') GameCenter.showLeaderboard(msg.leaderboard);
      else if (msg.type === 'haptic') {
        Haptics.impactAsync(
          msg.strength === 'heavy' ? Haptics.ImpactFeedbackStyle.Heavy : Haptics.ImpactFeedbackStyle.Medium
        );
      }
    } catch {
      /* ignore malformed messages */
    }
  }, []);

  return (
    <View style={styles.root}>
      <StatusBar hidden />
      <WebView
        source={{ html: gameHtml, baseUrl: 'https://tidebreaker.app/' }}
        originWhitelist={['*']}
        style={styles.web}
        onMessage={onMessage}
        javaScriptEnabled
        domStorageEnabled
        allowsInlineMediaPlayback
        mediaPlaybackRequiresUserAction={false}
        scrollEnabled={false}
        bounces={false}
        overScrollMode="never"
        contentInsetAdjustmentBehavior="never"
        setSupportMultipleWindows={false}
        textInteractionEnabled={false}
        allowsLinkPreview={false}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#2a93ea' },
  web: { flex: 1, backgroundColor: '#2a93ea' },
});
