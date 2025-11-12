# Quick start script for telemetry simulator

Write-Host "🎮 Player Experience Platform - Telemetry Simulator Setup" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""

# Check Python
try {
    $pythonVersion = python --version 2>&1
    Write-Host "✅ $pythonVersion detected" -ForegroundColor Green
    Write-Host ""
} catch {
    Write-Host "❌ Python is not installed" -ForegroundColor Red
    exit 1
}

# Install dependencies
Write-Host "📦 Installing dependencies..." -ForegroundColor Yellow
pip install -r requirements.txt

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to install dependencies" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "✅ Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "📚 Usage Examples:" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. Generate sample data locally:"
Write-Host "   python telemetry_simulator.py --sessions 5 --events 20 --output events.json"
Write-Host ""
Write-Host "2. Send to Azure Event Hubs:"
Write-Host "   python telemetry_simulator.py \"
Write-Host "     --endpoint https://your-apim.azure-api.net/api/telemetry \"
Write-Host "     --api-key YOUR_KEY \"
Write-Host "     --sessions 10 --events 50"
Write-Host ""
Write-Host "3. Run load test:"
Write-Host "   python telemetry_simulator.py \"
Write-Host "     --sessions 50 --events 200 --interval 0.5 \"
Write-Host "     --endpoint https://your-apim.azure-api.net/api/telemetry"
Write-Host ""
Write-Host "For more options: python telemetry_simulator.py --help"
Write-Host ""
