#!/bin/bash

# Player Experience Dashboard - Quick Setup Script
# This script installs dependencies and starts the development server

set -e

echo "🎮 Player Experience Dashboard - Setup"
echo "========================================"
echo ""

# Check Node.js version
if ! command -v node &> /dev/null; then
    echo "❌ Node.js is not installed. Please install Node.js 18+ first."
    exit 1
fi

NODE_VERSION=$(node -v | cut -d'v' -f2 | cut -d'.' -f1)
if [ "$NODE_VERSION" -lt 18 ]; then
    echo "❌ Node.js version must be 18 or higher. Current: $(node -v)"
    exit 1
fi

echo "✅ Node.js $(node -v) detected"
echo ""

# Check if in correct directory
if [ ! -f "package.json" ]; then
    echo "❌ Must run from src/webapp directory"
    exit 1
fi

# Install dependencies
echo "📦 Installing dependencies..."
npm install

echo ""
echo "✅ Dependencies installed successfully!"
echo ""

# Check for .env.local
if [ ! -f ".env.local" ]; then
    echo "⚠️  No .env.local file found"
    echo "📋 Creating from template..."
    cp .env.example .env.local
    echo "✅ Created .env.local - Please update with your Azure endpoints"
    echo ""
    echo "Required environment variables:"
    echo "  - NEXT_PUBLIC_WEBPUBSUB_URL"
    echo "  - NEXT_PUBLIC_API_ENDPOINT"
    echo "  - NEXT_PUBLIC_AAD_CLIENT_ID"
    echo "  - NEXT_PUBLIC_AAD_TENANT_ID"
    echo ""
else
    echo "✅ Found .env.local configuration"
fi

echo ""
echo "🚀 Setup complete!"
echo ""
echo "To start development server:"
echo "  npm run dev"
echo ""
echo "To build for production:"
echo "  npm run build"
echo ""
echo "Dashboard will be available at:"
echo "  http://localhost:3000"
echo ""
