#!/usr/bin/env python3
"""
Simple HTTP server to serve Flutter web app for ngrok deployment
"""

import http.server
import socketserver
import os
import sys
from pathlib import Path

# Configuration
PORT = 8080
WEB_DIR = "build/web"

class CustomHTTPRequestHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)
    
    def end_headers(self):
        # Add CORS headers for better compatibility
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, ngrok-skip-browser-warning')
        
        # Add security headers
        self.send_header('X-Frame-Options', 'SAMEORIGIN')
        self.send_header('X-Content-Type-Options', 'nosniff')
        
        # Cache control for static assets
        if self.path.endswith(('.js', '.css', '.woff2', '.woff', '.ttf')):
            self.send_header('Cache-Control', 'public, max-age=31536000')
        elif self.path.endswith('.html'):
            self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
        
        super().end_headers()
    
    def do_OPTIONS(self):
        # Handle preflight requests
        self.send_response(200)
        self.end_headers()
    
    def log_message(self, format, *args):
        # Custom logging format
        print(f"[{self.log_date_time_string()}] {format % args}")

def main():
    # Check if build directory exists
    web_path = Path(WEB_DIR)
    if not web_path.exists():
        print(f"❌ Error: {WEB_DIR} directory not found!")
        print("Please run 'flutter build web' first.")
        sys.exit(1)
    
    # Check if main files exist
    index_file = web_path / "index.html"
    if not index_file.exists():
        print(f"❌ Error: index.html not found in {WEB_DIR}")
        print("Please ensure Flutter build completed successfully.")
        sys.exit(1)
    
    print("🚀 Starting Krishna Voice Assistant Server")
    print(f"📁 Serving directory: {web_path.absolute()}")
    print(f"🌐 Local URL: http://localhost:{PORT}")
    print(f"🔗 ngrok URL: https://b3af934945ef.ngrok-free.app")
    print("=" * 50)
    
    try:
        with socketserver.TCPServer(("", PORT), CustomHTTPRequestHandler) as httpd:
            print(f"✅ Server running on port {PORT}")
            print("Press Ctrl+C to stop the server")
            print("=" * 50)
            httpd.serve_forever()
    except KeyboardInterrupt:
        print("\n🛑 Server stopped by user")
    except OSError as e:
        if e.errno == 48:  # Address already in use
            print(f"❌ Error: Port {PORT} is already in use")
            print("Please stop any other servers or use a different port")
        else:
            print(f"❌ Error starting server: {e}")
        sys.exit(1)

if __name__ == "__main__":
    main()
