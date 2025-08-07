# Flutter Web + ngrok Setup Guide

Flutter web apps require specific configuration to work properly with ngrok tunneling.

## Issue: Why Flutter Web + ngrok Shows Loading

1. **CORS Issues**: Flutter web has strict CORS policies
2. **Base URL Problems**: Flutter web expects specific base URLs
3. **Asset Loading**: Static assets may not load correctly through tunnels
4. **WebSocket Issues**: Hot reload and debugging features may break

## Solution 1: Configure Flutter for External Access

### Step 1: Run Flutter with Proper Host Binding

Instead of the default `flutter run -d chrome`, use:

```bash
# Bind to all interfaces (allows external access)
flutter run -d web-server --web-port 8080 --web-hostname 0.0.0.0

# Or for Chrome with external access
flutter run -d chrome --web-port 8080 --web-hostname 0.0.0.0
```

### Step 2: Start ngrok

In a separate terminal:
```bash
ngrok http 8080
```

### Step 3: Update Your .env for ngrok URL

Add your ngrok URL to `.env`:
```env
# Add your ngrok URL
NGROK_URL=https://abc123.ngrok.io

# Update Slack redirect URI to use ngrok
SLACK_WEB_REDIRECT_URI=https://abc123.ngrok.io/slack-callback.html
```

## Solution 2: Build and Serve Static Files

This is more reliable for external access:

### Step 1: Build the Web App
```bash
flutter build web
```

### Step 2: Serve the Built Files
```bash
# Using Python (if you have it)
cd build/web
python3 -m http.server 8080

# Or using Node.js serve
npm install -g serve
serve -s build/web -l 8080

# Or using any other static file server
```

### Step 3: Start ngrok
```bash
ngrok http 8080
```

## Solution 3: Use ngrok with Custom Domain (Recommended)

### Step 1: Get ngrok Auth Token
1. Sign up at [ngrok.com](https://ngrok.com)
2. Get your auth token
3. Configure it:
```bash
ngrok authtoken YOUR_AUTH_TOKEN
```

### Step 2: Use a Custom Subdomain
```bash
ngrok http 8080 --subdomain=krishna-voice-app
```

This gives you a consistent URL: `https://krishna-voice-app.ngrok.io`

### Step 3: Update Slack App Configuration
1. Go to your Slack app settings
2. Add the ngrok URL to redirect URIs:
   ```
   https://krishna-voice-app.ngrok.io/slack-callback.html
   ```

## Solution 4: Fix CORS Issues

If you're still seeing loading issues, create a simple HTML file to test:

### Create `build/web/test.html`:
```html
<!DOCTYPE html>
<html>
<head>
    <title>Test Page</title>
</head>
<body>
    <h1>Test Page</h1>
    <p>If you can see this, ngrok is working!</p>
    <script>
        console.log('JavaScript is working');
        fetch('/main.dart.js')
            .then(response => {
                console.log('Flutter assets loading:', response.ok);
            })
            .catch(error => {
                console.error('Flutter assets failed:', error);
            });
    </script>
</body>
</html>
```

Access `https://your-ngrok-url.ngrok.io/test.html` to verify.

## Solution 5: Development vs Production Setup

### For Development (with hot reload):
```bash
# Terminal 1: Start Flutter with external access
flutter run -d web-server --web-port 8080 --web-hostname 0.0.0.0

# Terminal 2: Start ngrok
ngrok http 8080
```

### For Production-like Testing:
```bash
# Terminal 1: Build and serve
flutter build web
cd build/web
python3 -m http.server 8080

# Terminal 2: Start ngrok
ngrok http 8080
```

## Troubleshooting

### 1. Still seeing loading screen?
- Check browser console for errors
- Verify ngrok is forwarding to the correct port
- Try accessing the local URL first: `http://localhost:8080`

### 2. Assets not loading?
- Make sure you're serving from the correct directory
- Check that `main.dart.js` is accessible
- Verify CORS headers if using a custom server

### 3. OAuth redirects not working?
- Update your Slack app's redirect URIs with the ngrok URL
- Make sure the redirect URI in your `.env` matches exactly
- Test the OAuth flow locally first

### 4. WebSocket errors?
- These are normal with ngrok for development
- Hot reload won't work through ngrok
- Use the built version for external testing

## Quick Test Commands

```bash
# Test 1: Verify local access
curl http://localhost:8080

# Test 2: Verify ngrok tunnel
curl https://your-ngrok-url.ngrok.io

# Test 3: Check if Flutter assets load
curl https://your-ngrok-url.ngrok.io/main.dart.js
```

## Recommended Workflow

1. **Development**: Use local Flutter with hot reload
2. **External Testing**: Build and serve static files through ngrok
3. **OAuth Testing**: Use ngrok URL in Slack app configuration
4. **Production**: Deploy to a proper hosting service

This approach ensures your Flutter web app works correctly through ngrok tunneling!
