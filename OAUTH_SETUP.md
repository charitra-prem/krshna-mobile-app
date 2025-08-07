# OAuth Setup Instructions

This app requires OAuth credentials for Gmail and Slack integration. Follow these steps to set up authentication:

## Gmail OAuth Setup

1. Go to the [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Enable the Gmail API:
   - Go to "APIs & Services" > "Library"
   - Search for "Gmail API" and enable it
4. Create OAuth 2.0 credentials:
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth 2.0 Client IDs"
   - Configure the consent screen if prompted
   - Choose "iOS" application type for iOS
   - Choose "Android" application type for Android
   - For iOS: Add your bundle identifier
   - For Android: Add your package name and SHA-1 certificate fingerprint

5. Download the configuration files:
   - For iOS: Download `GoogleService-Info.plist` and add to `ios/Runner/`
   - For Android: Download `google-services.json` and add to `android/app/`

## Slack OAuth Setup

1. Go to [Slack API](https://api.slack.com/apps)
2. Click "Create New App" > "From scratch"
3. Enter app name and select your workspace
4. Go to "OAuth & Permissions":
   - Add redirect URL: `com.example.krshnaMobileApp://oauth/slack`
   - Add the following User Token Scopes:
     - `channels:read`
     - `channels:history`
     - `chat:write`
     - `groups:read`
     - `groups:history`
     - `im:read`
     - `im:history`
     - `mpim:read`
     - `mpim:history`
     - `users:read`
     - `search:read`
     - `files:read`

5. Update the Slack credentials in `lib/services/oauth_service.dart`:
   ```dart
   static const String _slackClientId = 'YOUR_SLACK_CLIENT_ID';
   static const String _slackClientSecret = 'YOUR_SLACK_CLIENT_SECRET';
   ```

## URL Scheme Setup

### iOS
Add to `ios/Runner/Info.plist`:
```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLName</key>
        <string>slack-oauth</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>com.example.krshnaMobileApp</string>
        </array>
    </dict>
</array>
```

### Android
Add to `android/app/src/main/AndroidManifest.xml` inside the main activity:
```xml
<intent-filter android:autoVerify="true">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="com.example.krshnaMobileApp" />
</intent-filter>
```

## Testing

1. Gmail authentication should work out of the box with Google Sign-In
2. Slack authentication requires the deep link handling to be implemented
3. Test on physical devices as OAuth flows may not work properly in simulators

## Security Notes

- Never commit OAuth secrets to version control
- Use environment variables or secure configuration management in production
- Implement proper token refresh mechanisms
- Follow OAuth 2.0 security best practices
