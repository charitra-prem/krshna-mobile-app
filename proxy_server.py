#!/usr/bin/env python3
"""
Flask proxy server to handle CORS issues with external APIs
Serves Flutter web app and proxies API calls to avoid CORS
"""

from flask import Flask, request, jsonify, send_from_directory, Response
from flask_cors import CORS
import requests
import os
import json
from pathlib import Path

app = Flask(__name__)
CORS(app)  # Enable CORS for all routes

# Configuration
WEB_DIR = "build/web"
PORT = 8080

# API endpoints that need proxying
SLACK_API_BASE = "https://slack.com/api"
GMAIL_API_BASE = "https://gmail.googleapis.com"
OPENROUTER_API_BASE = "https://openrouter.ai/api/v1"

@app.route('/api/slack/<path:endpoint>', methods=['GET', 'POST', 'OPTIONS'])
def proxy_slack_api(endpoint):
    """Proxy requests to Slack API to avoid CORS issues"""
    if request.method == 'OPTIONS':
        return '', 200
    
    url = f"{SLACK_API_BASE}/{endpoint}"
    
    # Forward headers (especially Authorization)
    headers = {}
    if 'Authorization' in request.headers:
        headers['Authorization'] = request.headers['Authorization']
    if 'Content-Type' in request.headers:
        headers['Content-Type'] = request.headers['Content-Type']
    
    try:
        if request.method == 'GET':
            # Forward query parameters
            response = requests.get(url, params=request.args, headers=headers)
        else:  # POST
            # Forward form data or JSON
            if request.is_json:
                response = requests.post(url, json=request.json, headers=headers)
            else:
                response = requests.post(url, data=request.form, headers=headers)
        
        # Return the response with CORS headers
        return Response(
            response.content,
            status=response.status_code,
            headers={
                'Content-Type': response.headers.get('Content-Type', 'application/json'),
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
                'Access-Control-Allow-Headers': 'Content-Type, Authorization',
            }
        )
    except requests.RequestException as e:
        return jsonify({'error': f'Proxy request failed: {str(e)}'}), 500

@app.route('/api/gmail/<path:endpoint>', methods=['GET', 'POST', 'OPTIONS'])
def proxy_gmail_api(endpoint):
    """Proxy requests to Gmail API to avoid CORS issues"""
    if request.method == 'OPTIONS':
        return '', 200
    
    url = f"{GMAIL_API_BASE}/{endpoint}"
    
    # Forward headers
    headers = {}
    if 'Authorization' in request.headers:
        headers['Authorization'] = request.headers['Authorization']
    if 'Content-Type' in request.headers:
        headers['Content-Type'] = request.headers['Content-Type']
    
    try:
        if request.method == 'GET':
            response = requests.get(url, params=request.args, headers=headers)
        else:  # POST
            if request.is_json:
                response = requests.post(url, json=request.json, headers=headers)
            else:
                response = requests.post(url, data=request.form, headers=headers)
        
        return Response(
            response.content,
            status=response.status_code,
            headers={
                'Content-Type': response.headers.get('Content-Type', 'application/json'),
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
                'Access-Control-Allow-Headers': 'Content-Type, Authorization',
            }
        )
    except requests.RequestException as e:
        return jsonify({'error': f'Proxy request failed: {str(e)}'}), 500

@app.route('/api/openrouter/<path:endpoint>', methods=['GET', 'POST', 'OPTIONS'])
def proxy_openrouter_api(endpoint):
    """Proxy requests to OpenRouter API to avoid CORS issues"""
    if request.method == 'OPTIONS':
        return '', 200
    
    url = f"{OPENROUTER_API_BASE}/{endpoint}"
    
    # Forward headers
    headers = {}
    if 'Authorization' in request.headers:
        headers['Authorization'] = request.headers['Authorization']
    if 'Content-Type' in request.headers:
        headers['Content-Type'] = request.headers['Content-Type']
    if 'HTTP-Referer' in request.headers:
        headers['HTTP-Referer'] = request.headers['HTTP-Referer']
    if 'X-Title' in request.headers:
        headers['X-Title'] = request.headers['X-Title']
    
    try:
        if request.method == 'GET':
            response = requests.get(url, params=request.args, headers=headers)
        else:  # POST
            if request.is_json:
                response = requests.post(url, json=request.json, headers=headers)
            else:
                response = requests.post(url, data=request.form, headers=headers)
        
        return Response(
            response.content,
            status=response.status_code,
            headers={
                'Content-Type': response.headers.get('Content-Type', 'application/json'),
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
                'Access-Control-Allow-Headers': 'Content-Type, Authorization, HTTP-Referer, X-Title',
            }
        )
    except requests.RequestException as e:
        return jsonify({'error': f'Proxy request failed: {str(e)}'}), 500

@app.route('/')
def serve_index():
    """Serve the main Flutter app"""
    return send_from_directory(WEB_DIR, 'index.html')

@app.route('/<path:filename>')
def serve_static(filename):
    """Serve static files from the Flutter build"""
    try:
        return send_from_directory(WEB_DIR, filename)
    except FileNotFoundError:
        # For Flutter routing, serve index.html for unknown routes
        if not filename.startswith('api/') and '.' not in filename:
            return send_from_directory(WEB_DIR, 'index.html')
        return "File not found", 404

@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors by serving index.html (for Flutter routing)"""
    return send_from_directory(WEB_DIR, 'index.html')

if __name__ == '__main__':
    # Check if build directory exists
    web_path = Path(WEB_DIR)
    if not web_path.exists():
        print(f"❌ Error: {WEB_DIR} directory not found!")
        print("Please run 'flutter build web' first.")
        exit(1)
    
    print("🚀 Starting Krishna Voice Assistant Proxy Server")
    print(f"📁 Serving directory: {web_path.absolute()}")
    print(f"🌐 Local URL: http://localhost:{PORT}")
    print(f"🔗 ngrok URL: https://b3af934945ef.ngrok-free.app")
    print("🔄 API Proxy enabled for Slack, Gmail, and OpenRouter")
    print("=" * 60)
    
    app.run(host='0.0.0.0', port=PORT, debug=False)
