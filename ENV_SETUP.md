# Environment Setup Guide

This app requires several API keys and OAuth credentials to function properly. Follow this guide to set up your environment.

## 1. Create .env File

Copy the `.env.example` file to `.env` and fill in your actual credentials:

```bash
cp .env.example .env
```

## 2. OpenRouter API Setup

1. Go to [OpenRouter](https://openrouter.ai/)
2. Sign up for an account
3. Navigate to "Keys" in your dashboard
4. Create a new API key
5. Add it to your `.env` file:
   ```
   OPENROUTER_API_KEY=your_actual_api_key_here
   ```

### Available Models
You can use any of these models by updating `OPENROUTER_MODEL` in your `.env`:
- `deepseek/deepseek-chat` (Default - good balance of speed and quality)
- `anthropic/claude-3.5-sonnet` (High quality, more expensive)
- `openai/gpt-4-turbo` (OpenAI's latest)
- `meta-llama/llama-3.1-405b-instruct` (Open source, very capable)

## 3. Gmail OAuth Setup

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select existing one
3. Enable Gmail API:
   - Go to "APIs & Services" > "Library"
   - Search for "Gmail API" and enable it
4. Create OAuth 2.0 credentials:
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth 2.0 Client IDs"
   - Configure consent screen if prompted
   - Choose application type based on your platform
5. Add your client ID to `.env`:
   ```
   GOOGLE_CLIENT_ID=your_google_client_id.googleusercontent.com
   ```

### Platform-specific setup:

#### iOS
1. Download `GoogleService-Info.plist`
2. Add it to `ios/Runner/` directory
3. Add URL scheme to `ios/Runner/Info.plist`:
   ```xml
   <key>CFBundleURLTypes</key>
   <array>
       <dict>
           <key>CFBundleURLName</key>
           <string>google-oauth</string>
           <key>CFBundleURLSchemes</key>
           <array>
               <string>YOUR_REVERSED_CLIENT_ID</string>
           </array>
       </dict>
   </array>
   ```

#### Android
1. Download `google-services.json`
2. Add it to `android/app/` directory
3. Add to `android/build.gradle`:
   ```gradle
   dependencies {
       classpath 'com.google.gms:google-services:4.3.15'
   }
   ```
4. Add to `android/app/build.gradle`:
   ```gradle
   apply plugin: 'com.google.gms.google-services'
   ```

## 4. Slack OAuth Setup

1. Go to [Slack API](https://api.slack.com/apps)
2. Click "Create New App" > "From scratch"
3. Enter app name and select workspace
4. Go to "OAuth & Permissions":
   - Add redirect URL: `com.example.krshnaMobileApp://oauth/slack`
   - Add User Token Scopes:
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
5. Add credentials to `.env`:
   ```
   SLACK_CLIENT_ID=your_slack_client_id
   SLACK_CLIENT_SECRET=your_slack_client_secret
   ```

### Deep Link Setup for Slack

#### iOS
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

#### Android
Add to `android/app/src/main/AndroidManifest.xml` inside the main activity:
```xml
<intent-filter android:autoVerify="true">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="com.example.krshnaMobileApp" />
</intent-filter>
```

## 5. Security Best Practices

- Never commit your `.env` file to version control
- Add `.env` to your `.gitignore` file
- Use different API keys for development and production
- Regularly rotate your API keys
- Monitor API usage and costs

## 6. Testing Your Setup

1. Run `flutter pub get` to install dependencies
2. Start the app with `flutter run`
3. Try authenticating with Gmail and Slack
4. Test voice commands like:
   - "Check my emails"
   - "Send a message to #general on Slack"
   - "How many unread emails do I have?"

## Troubleshooting

### Common Issues:

1. **"API key not configured"**: Make sure your `.env` file is in the root directory and contains the correct keys
2. **Gmail authentication fails**: Check that Gmail API is enabled and OAuth consent screen is configured
3. **Slack authentication fails**: Verify redirect URI matches exactly in Slack app settings
4. **Deep links not working**: Ensure URL schemes are properly configured for your platform

### Getting Help:

- Check the console logs for detailed error messages
- Verify all environment variables are set correctly
- Test API keys independently using curl or Postman
- Ensure all required scopes are granted for OAuth apps
