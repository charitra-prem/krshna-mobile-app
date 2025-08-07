# Slack OAuth Setup for Web/Chrome

This guide explains how to set up Slack OAuth for web deployment (Chrome testing).

## 1. Slack App Configuration

1. Go to [Slack API](https://api.slack.com/apps)
2. Click "Create New App" > "From scratch"
3. Enter app name and select your workspace
4. Go to "OAuth & Permissions"

### Required Scopes
Add these **User Token Scopes** (not Bot Token Scopes):
- `channels:read`
- `channels:history`
- `users:read`
- `users:read.email`

### Redirect URLs
Add these redirect URLs in your Slack app settings:
- For local testing: `http://localhost:8080/slack-callback.html`
- For production: `https://your-domain.com/slack-callback.html`

## 2. Deploy Callback Handler

### Option A: Local Testing
1. Copy `web/slack-callback.html` to your Flutter web build directory
2. Run `flutter build web`
3. Serve the web directory (e.g., `python -m http.server 8080` in the build/web directory)
4. Use `http://localhost:8080/slack-callback.html` as your redirect URI

### Option B: Production Deployment
1. Deploy the `slack-callback.html` file to your web server
2. Ensure it's accessible at `https://your-domain.com/slack-callback.html`
3. Update your Slack app's redirect URI accordingly

## 3. Environment Configuration

Update your `.env` file:
```
SLACK_CLIENT_ID=your_slack_client_id
SLACK_CLIENT_SECRET=your_slack_client_secret
SLACK_REDIRECT_URI=http://localhost:8080/slack-callback.html
```

## 4. Authentication Flow

1. Click "Connect Slack" in the app
2. You'll be redirected to Slack's OAuth page
3. Authorize the app with your Slack workspace
4. You'll be redirected to the callback page
5. Copy the authorization code and state from the callback page
6. Paste them into the dialog in the Flutter app
7. Click "Complete Authentication"

## 5. Testing

1. Start your Flutter web app: `flutter run -d chrome`
2. Click "Connect Slack"
3. Complete the OAuth flow as described above
4. Test voice commands like:
   - "Show me my Slack channels"
   - "Get messages from #general"
   - "Who is in my workspace?"

## 6. Troubleshooting

### Common Issues:

1. **"Invalid redirect URI"**: Make sure the redirect URI in your Slack app exactly matches the one in your .env file
2. **"Invalid scope"**: Ensure you're adding User Token Scopes, not Bot Token Scopes
3. **Callback page not loading**: Check that slack-callback.html is properly deployed and accessible
4. **CORS errors**: Make sure your web server serves the callback page with proper headers

### Debugging:
- Check browser console for errors
- Verify the callback URL is accessible in a separate browser tab
- Ensure all environment variables are set correctly
- Test the OAuth flow manually by visiting the authorization URL

## 7. Production Considerations

- Use HTTPS for production redirect URIs
- Implement proper error handling for failed OAuth flows
- Consider using a more sophisticated callback handler with server-side processing
- Store tokens securely and implement token refresh if needed
