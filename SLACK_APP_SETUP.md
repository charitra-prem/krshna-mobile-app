# Complete Slack App Setup Guide

This guide will walk you through creating a Slack app from scratch that works with your Flutter web application.

## Step 1: Create a New Slack App

1. Go to [https://api.slack.com/apps](https://api.slack.com/apps)
2. Click **"Create New App"**
3. Choose **"From scratch"**
4. Fill in the details:
   - **App Name**: `Krishna Voice Assistant`
   - **Pick a workspace**: Select your workspace
5. Click **"Create App"**

## Step 2: Configure OAuth & Permissions

1. In your app dashboard, go to **"OAuth & Permissions"** in the left sidebar
2. Scroll down to **"Redirect URLs"**
3. Click **"Add New Redirect URL"**
4. Add these URLs (add all of them to cover different ports):
   ```
   http://localhost:3000/slack-callback.html
   http://localhost:8080/slack-callback.html
   http://localhost:8000/slack-callback.html
   http://localhost:5000/slack-callback.html
   http://localhost:49403/slack-callback.html
   http://localhost:4000/slack-callback.html
   http://localhost:9000/slack-callback.html
   ```
5. Click **"Save URLs"**

## Step 3: Add User Token Scopes

Still in **"OAuth & Permissions"**, scroll down to **"User Token Scopes"** (NOT Bot Token Scopes):

Add these scopes:
- `channels:read` - View basic information about public channels in a workspace
- `channels:history` - View messages and other content in public channels
- `users:read` - View people in a workspace
- `users:read.email` - View email addresses of people in a workspace

**Important**: Make sure you're adding these to **User Token Scopes**, not Bot Token Scopes!

## Step 4: Get Your Credentials

1. At the top of the **"OAuth & Permissions"** page, you'll see:
   - **Client ID**: Copy this value
   - **Client Secret**: Copy this value (click "Show" first)

## Step 5: Update Your .env File

Add these to your `.env` file:
```env
SLACK_CLIENT_ID=your_client_id_here
SLACK_CLIENT_SECRET=your_client_secret_here
```

## Step 6: Install App to Workspace (Optional for Testing)

1. Go to **"Install App"** in the left sidebar
2. Click **"Install to Workspace"**
3. Review permissions and click **"Allow"**
4. You'll get a User OAuth Token - you don't need to copy this as the app will generate it

## Step 7: Test the Integration

1. Make sure your `.env` file has the correct values
2. Run your Flutter app: `flutter run -d chrome`
3. Click "Connect Slack"
4. You should be redirected to Slack's authorization page
5. After authorizing, copy the code from the URL and paste it in the dialog

## Troubleshooting

### Common Issues:

1. **"redirect_uri did not match"**: 
   - Make sure you added the exact URL to your Slack app's redirect URLs
   - The port number changes each time you run the app, so add multiple common ports

2. **"invalid_scope"**:
   - Make sure you added scopes to **User Token Scopes**, not Bot Token Scopes
   - Double-check the scope names are exactly as listed above

3. **"invalid_client_id"**:
   - Verify your Client ID is correct in the `.env` file
   - Make sure there are no extra spaces or quotes

### Getting the Authorization Code:

After clicking "Allow" in Slack, you'll be redirected to a URL like:
```
http://localhost:PORT/slack-callback.html?code=1234567890.1234567890.abcdef&state=xyz
```

Copy everything between `code=` and `&state=` (the `1234567890.1234567890.abcdef` part).

## Alternative: Use Slack CLI (if you prefer)

If you want to use the Slack CLI instead:

1. Install Slack CLI:
   ```bash
   # macOS
   brew install slack-cli
   
   # Or download from https://api.slack.com/automation/cli
   ```

2. Create app with CLI:
   ```bash
   slack create my-app --template basic-app
   cd my-app
   slack run
   ```

3. Configure the app through the web interface as described above.

## Security Notes

- Never commit your Client Secret to version control
- Use different apps for development and production
- Regularly rotate your credentials
- Only request the minimum scopes you need

## Next Steps

Once your Slack app is configured:
1. Test the OAuth flow
2. Try voice commands like "Show me my Slack channels"
3. Check that the app can read your channels and messages
