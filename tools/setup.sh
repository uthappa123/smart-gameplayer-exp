#!/bin/bash
# Quick start script for telemetry simulator

set -e

echo "🎮 Player Experience Platform - Telemetry Simulator Setup"
echo "=========================================================="
echo ""

# Check Python
if ! command -v python3 &> /dev/null; then
    echo "❌ Python 3 is not installed"
    exit 1
fi

echo "✅ Python $(python3 --version) detected"
echo ""

# Install dependencies
echo "📦 Installing dependencies..."
pip install -r requirements.txt

echo ""
echo "✅ Setup complete!"
echo ""
echo "📚 Usage Examples:"
echo ""
echo "1. Generate sample data locally:"
echo "   python telemetry_simulator.py --sessions 5 --events 20 --output events.json"
echo ""
echo "2. Send to Azure Event Hubs:"
echo "   python telemetry_simulator.py \\"
echo "     --endpoint https://your-apim.azure-api.net/api/telemetry \\"
echo "     --api-key YOUR_KEY \\"
echo "     --sessions 10 --events 50"
echo ""
echo "3. Run load test:"
echo "   python telemetry_simulator.py \\"
echo "     --sessions 50 --events 200 --interval 0.5 \\"
echo "     --endpoint https://your-apim.azure-api.net/api/telemetry"
echo ""
echo "For more options: python telemetry_simulator.py --help"
echo ""
