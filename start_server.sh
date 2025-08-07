#!/bin/bash

# Krishna Voice Assistant - Server Startup Script
echo "🚀 Starting Krishna Voice Assistant Server"
echo "=" * 50

# Check if build directory exists
if [ ! -d "build/web" ]; then
    echo "❌ Error: build/web directory not found!"
    echo "Building Flutter web app..."
    flutter build web --release
    if [ $? -ne 0 ]; then
        echo "❌ Flutter build failed!"
        exit 1
    fi
fi

# Activate virtual environment
if [ ! -d "venv" ]; then
    echo "❌ Error: Virtual environment not found!"
    echo "Please run: python3 -m venv venv && source venv/bin/activate && pip install -r requirements.txt"
    exit 1
fi

echo "🔧 Activating virtual environment..."
source venv/bin/activate

# Check if dependencies are installed
python -c "import flask, flask_cors, requests" 2>/dev/null
if [ $? -ne 0 ]; then
    echo "📦 Installing dependencies..."
    pip install -r requirements.txt
fi

echo "🌐 Starting proxy server on port 8080..."
echo "📱 Local URL: http://localhost:8080"
echo "🔗 ngrok URL: https://b3af934945ef.ngrok-free.app"
echo "🔄 API Proxy enabled for Slack, Gmail, and OpenRouter"
echo "=" * 50
echo "Press Ctrl+C to stop the server"
echo ""

# Start the Flask proxy server
python proxy_server.py
