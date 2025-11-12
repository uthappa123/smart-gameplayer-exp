# Player Experience Dashboard - Setup Script
# This script installs dependencies and starts the development server

Write-Host "🎮 Player Experience Dashboard - Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check Node.js version
try {
    $nodeVersion = node -v
    $versionNumber = [int]($nodeVersion -replace 'v(\d+)\..*', '$1')
    
    if ($versionNumber -lt 18) {
        Write-Host "❌ Node.js version must be 18 or higher. Current: $nodeVersion" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "✅ Node.js $nodeVersion detected" -ForegroundColor Green
    Write-Host ""
} catch {
    Write-Host "❌ Node.js is not installed. Please install Node.js 18+ first." -ForegroundColor Red
    exit 1
}

# Check if in correct directory
if (-not (Test-Path "package.json")) {
    Write-Host "❌ Must run from src/webapp directory" -ForegroundColor Red
    exit 1
}

# Install dependencies
Write-Host "📦 Installing dependencies..." -ForegroundColor Yellow
npm install

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to install dependencies" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "✅ Dependencies installed successfully!" -ForegroundColor Green
Write-Host ""

# Check for .env.local
if (-not (Test-Path ".env.local")) {
    Write-Host "⚠️  No .env.local file found" -ForegroundColor Yellow
    Write-Host "📋 Creating from template..." -ForegroundColor Yellow
    Copy-Item ".env.example" ".env.local"
    Write-Host "✅ Created .env.local - Please update with your Azure endpoints" -ForegroundColor Green
    Write-Host ""
    Write-Host "Required environment variables:" -ForegroundColor Cyan
    Write-Host "  - NEXT_PUBLIC_WEBPUBSUB_URL"
    Write-Host "  - NEXT_PUBLIC_API_ENDPOINT"
    Write-Host "  - NEXT_PUBLIC_AAD_CLIENT_ID"
    Write-Host "  - NEXT_PUBLIC_AAD_TENANT_ID"
    Write-Host ""
} else {
    Write-Host "✅ Found .env.local configuration" -ForegroundColor Green
}

Write-Host ""
Write-Host "🚀 Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "To start development server:" -ForegroundColor Cyan
Write-Host "  npm run dev"
Write-Host ""
Write-Host "To build for production:" -ForegroundColor Cyan
Write-Host "  npm run build"
Write-Host ""
Write-Host "Dashboard will be available at:" -ForegroundColor Cyan
Write-Host "  http://localhost:3000"
Write-Host ""
