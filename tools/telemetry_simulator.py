#!/usr/bin/env python3
"""
Player Session Telemetry Simulator
Generates realistic gaming telemetry data for testing the Player Experience Platform
"""

import json
import random
import time
import uuid
from datetime import datetime, timedelta
from typing import Dict, List, Optional
import argparse
import sys

try:
    import requests
except ImportError:
    print("❌ Missing required package: requests")
    print("Install with: pip install requests")
    sys.exit(1)


class TelemetrySimulator:
    """Simulates realistic gaming player telemetry data"""
    
    # Regional configurations
    REGIONS = {
        'us-east': {'base_latency': 25, 'variance': 10, 'player_weight': 0.30},
        'us-west': {'base_latency': 35, 'variance': 12, 'player_weight': 0.25},
        'eu-west': {'base_latency': 42, 'variance': 15, 'player_weight': 0.20},
        'asia-pacific': {'base_latency': 58, 'variance': 20, 'player_weight': 0.15},
        'south-america': {'base_latency': 72, 'variance': 25, 'player_weight': 0.07},
        'middle-east': {'base_latency': 45, 'variance': 18, 'player_weight': 0.03},
    }
    
    # Device types and their characteristics
    DEVICES = {
        'PC': {'base_fps': 120, 'variance': 20, 'weight': 0.50},
        'PlayStation': {'base_fps': 60, 'variance': 5, 'weight': 0.25},
        'Xbox': {'base_fps': 60, 'variance': 5, 'weight': 0.20},
        'Mobile': {'base_fps': 30, 'variance': 10, 'weight': 0.05},
    }
    
    # GPU models
    GPU_MODELS = [
        'NVIDIA RTX 4090', 'NVIDIA RTX 4080', 'NVIDIA RTX 3080',
        'AMD RX 7900 XTX', 'AMD RX 6800 XT', 'Intel Arc A770',
        'Console GPU', 'Mobile GPU'
    ]
    
    # ISP providers
    ISP_PROVIDERS = [
        'Comcast', 'AT&T', 'Verizon', 'Charter', 'Cox',
        'BT', 'Virgin Media', 'Deutsche Telekom', 'Orange',
        'China Telecom', 'NTT', 'Telstra'
    ]
    
    # Game modes
    GAME_MODES = [
        'Battle Royale', 'Team Deathmatch', 'Capture the Flag',
        'Search and Destroy', 'Domination', 'Free for All'
    ]
    
    def __init__(self, event_hub_endpoint: Optional[str] = None, api_key: Optional[str] = None):
        """
        Initialize the telemetry simulator
        
        Args:
            event_hub_endpoint: Azure Event Hubs endpoint URL
            api_key: API key for authentication
        """
        self.event_hub_endpoint = event_hub_endpoint
        self.api_key = api_key
        self.session = requests.Session()
        if api_key:
            self.session.headers.update({'Authorization': f'Bearer {api_key}'})
        
        self.active_sessions: Dict[str, Dict] = {}
        self.player_profiles: Dict[str, Dict] = {}
    
    def generate_player_id(self) -> str:
        """Generate a unique player ID"""
        return f"player_{uuid.uuid4().hex[:12]}"
    
    def get_or_create_player(self) -> str:
        """Get existing player or create new one"""
        if random.random() < 0.7 and self.player_profiles:  # 70% reuse existing
            return random.choice(list(self.player_profiles.keys()))
        
        player_id = self.generate_player_id()
        self.player_profiles[player_id] = {
            'created_at': datetime.utcnow(),
            'total_sessions': 0,
            'skill_level': random.randint(1, 100),
            'is_whale': random.random() < 0.05,  # 5% whales
        }
        return player_id
    
    def select_region(self) -> str:
        """Select region based on weighted distribution"""
        regions = list(self.REGIONS.keys())
        weights = [self.REGIONS[r]['player_weight'] for r in regions]
        return random.choices(regions, weights=weights)[0]
    
    def select_device(self) -> str:
        """Select device type based on weighted distribution"""
        devices = list(self.DEVICES.keys())
        weights = [self.DEVICES[d]['weight'] for d in devices]
        return random.choices(devices, weights=weights)[0]
    
    def calculate_qoe(self, latency: float, jitter: float, packet_loss: float, fps: float) -> float:
        """
        Calculate Quality of Experience score (0-100)
        Formula: weighted average of latency (30%), jitter (20%), packet loss (30%), FPS (20%)
        """
        # Normalize metrics to 0-100 scale (higher is better)
        latency_score = max(0, 100 - (latency / 2))  # 0ms = 100, 200ms = 0
        jitter_score = max(0, 100 - (jitter * 4))    # 0ms = 100, 25ms = 0
        packet_loss_score = max(0, 100 - (packet_loss * 10))  # 0% = 100, 10% = 0
        fps_score = min(100, (fps / 60) * 100)       # 60fps = 100
        
        qoe = (
            latency_score * 0.30 +
            jitter_score * 0.20 +
            packet_loss_score * 0.30 +
            fps_score * 0.20
        )
        
        return round(qoe, 2)
    
    def generate_telemetry_event(self, session_id: str, player_id: str, 
                                  region: str, device_type: str,
                                  time_in_session: int) -> Dict:
        """Generate a single telemetry event"""
        
        # Get regional characteristics
        region_config = self.REGIONS[region]
        device_config = self.DEVICES[device_type]
        
        # Generate network metrics with some correlation
        base_latency = region_config['base_latency']
        latency = max(5, random.gauss(base_latency, region_config['variance']))
        jitter = max(0, random.gauss(latency * 0.1, 2))
        packet_loss = max(0, random.gauss(0.5, 0.5))  # Low packet loss normally
        
        # Introduce occasional degradation (5% chance)
        if random.random() < 0.05:
            latency *= random.uniform(1.5, 3.0)
            packet_loss *= random.uniform(2.0, 5.0)
        
        # Generate FPS based on device
        base_fps = device_config['base_fps']
        fps = max(15, random.gauss(base_fps, device_config['variance']))
        
        # FPS drops if high latency
        if latency > 100:
            fps *= random.uniform(0.7, 0.9)
        
        # Calculate QoE
        qoe_score = self.calculate_qoe(latency, jitter, packet_loss, fps)
        
        # Generate event
        event = {
            'eventId': str(uuid.uuid4()),
            'eventType': 'PlayerTelemetry',
            'timestamp': datetime.utcnow().isoformat() + 'Z',
            'sessionId': session_id,
            'playerId': player_id,
            'region': region,
            'deviceType': device_type,
            'gameMode': random.choice(self.GAME_MODES),
            'gameVersion': '2.5.1',
            
            # Network metrics
            'latency': round(latency, 2),
            'jitter': round(jitter, 2),
            'packetLoss': round(packet_loss, 3),
            
            # Performance metrics
            'fps': round(fps, 1),
            'cpuUsage': round(random.uniform(40, 85), 1),
            'gpuUsage': round(random.uniform(60, 95), 1),
            'memoryUsage': round(random.uniform(50, 80), 1),
            
            # Device info
            'gpuModel': random.choice(self.GPU_MODELS),
            'driverVersion': f"{random.randint(500, 550)}.{random.randint(10, 99)}",
            'isp': random.choice(self.ISP_PROVIDERS),
            
            # Session info
            'timeInSession': time_in_session,
            'kills': random.randint(0, 25),
            'deaths': random.randint(0, 20),
            'assists': random.randint(0, 15),
            'score': random.randint(500, 5000),
            
            # Errors/issues
            'crashCount': 1 if random.random() < 0.02 else 0,  # 2% crash rate
            'errorCount': random.randint(0, 3),
            'disconnectCount': 1 if random.random() < 0.01 else 0,  # 1% disconnect
            
            # Calculated metric
            'qoeScore': qoe_score,
        }
        
        return event
    
    def start_session(self) -> Dict:
        """Start a new player session"""
        session_id = str(uuid.uuid4())
        player_id = self.get_or_create_player()
        region = self.select_region()
        device_type = self.select_device()
        
        session_info = {
            'session_id': session_id,
            'player_id': player_id,
            'region': region,
            'device_type': device_type,
            'start_time': datetime.utcnow(),
            'events_sent': 0,
        }
        
        self.active_sessions[session_id] = session_info
        self.player_profiles[player_id]['total_sessions'] += 1
        
        return session_info
    
    def end_session(self, session_id: str):
        """End a player session"""
        if session_id in self.active_sessions:
            del self.active_sessions[session_id]
    
    def send_event(self, event: Dict) -> bool:
        """
        Send event to Event Hubs endpoint
        
        Returns:
            True if successful, False otherwise
        """
        if not self.event_hub_endpoint:
            return False
        
        try:
            response = self.session.post(
                self.event_hub_endpoint,
                json=event,
                timeout=5
            )
            response.raise_for_status()
            return True
        except requests.exceptions.RequestException as e:
            print(f"❌ Failed to send event: {e}")
            return False
    
    def simulate_sessions(self, num_sessions: int = 10, events_per_session: int = 20,
                          event_interval: float = 1.0, output_file: Optional[str] = None):
        """
        Simulate multiple player sessions
        
        Args:
            num_sessions: Number of concurrent sessions to simulate
            events_per_session: Number of events per session
            event_interval: Seconds between events
            output_file: Optional JSON file to save events
        """
        print(f"\n🎮 Starting Telemetry Simulator")
        print(f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print(f"📊 Sessions: {num_sessions}")
        print(f"📈 Events per session: {events_per_session}")
        print(f"⏱️  Event interval: {event_interval}s")
        if self.event_hub_endpoint:
            print(f"🌐 Endpoint: {self.event_hub_endpoint}")
        if output_file:
            print(f"💾 Output file: {output_file}")
        print(f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
        
        all_events = []
        events_sent = 0
        events_failed = 0
        
        # Start sessions
        sessions = [self.start_session() for _ in range(num_sessions)]
        
        try:
            for event_num in range(events_per_session):
                batch_events = []
                
                for session in sessions:
                    # Random chance to end session early (10%)
                    if random.random() < 0.1:
                        self.end_session(session['session_id'])
                        sessions.remove(session)
                        # Start a new session
                        new_session = self.start_session()
                        sessions.append(new_session)
                        session = new_session
                    
                    # Calculate time in session
                    time_delta = datetime.utcnow() - session['start_time']
                    time_in_session = int(time_delta.total_seconds())
                    
                    # Generate event
                    event = self.generate_telemetry_event(
                        session['session_id'],
                        session['player_id'],
                        session['region'],
                        session['device_type'],
                        time_in_session
                    )
                    
                    batch_events.append(event)
                    all_events.append(event)
                    session['events_sent'] += 1
                    
                    # Send to endpoint if configured
                    if self.event_hub_endpoint:
                        if self.send_event(event):
                            events_sent += 1
                        else:
                            events_failed += 1
                
                # Progress update
                progress = ((event_num + 1) / events_per_session) * 100
                avg_qoe = sum(e['qoeScore'] for e in batch_events) / len(batch_events)
                print(f"[{progress:5.1f}%] Sent {len(batch_events)} events | "
                      f"Avg QoE: {avg_qoe:5.1f} | "
                      f"Active sessions: {len(sessions)}", end='\r')
                
                time.sleep(event_interval)
            
            print("\n")  # New line after progress
            
        except KeyboardInterrupt:
            print("\n\n⚠️  Simulation interrupted by user")
        
        # Clean up
        for session in sessions:
            self.end_session(session['session_id'])
        
        # Save to file if requested
        if output_file:
            with open(output_file, 'w') as f:
                json.dump(all_events, f, indent=2)
            print(f"✅ Saved {len(all_events)} events to {output_file}")
        
        # Summary
        print(f"\n📊 Simulation Summary")
        print(f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print(f"Total events generated: {len(all_events)}")
        if self.event_hub_endpoint:
            print(f"Events sent: {events_sent}")
            print(f"Events failed: {events_failed}")
            print(f"Success rate: {(events_sent / len(all_events) * 100):.1f}%")
        
        if all_events:
            avg_qoe = sum(e['qoeScore'] for e in all_events) / len(all_events)
            print(f"Average QoE: {avg_qoe:.2f}")
            
            region_counts = {}
            for event in all_events:
                region = event['region']
                region_counts[region] = region_counts.get(region, 0) + 1
            
            print(f"\nRegional distribution:")
            for region, count in sorted(region_counts.items(), key=lambda x: x[1], reverse=True):
                pct = (count / len(all_events)) * 100
                print(f"  {region:15} {count:5} ({pct:5.1f}%)")
        
        print(f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")


def main():
    parser = argparse.ArgumentParser(
        description='Player Session Telemetry Simulator for Gaming Platform',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog='''
Examples:
  # Generate 100 events locally (no sending)
  python telemetry_simulator.py --sessions 5 --events 20 --output events.json
  
  # Send events to Event Hubs
  python telemetry_simulator.py --endpoint https://your-apim.azure-api.net/telemetry --api-key YOUR_KEY
  
  # Continuous simulation with slow rate
  python telemetry_simulator.py --sessions 10 --events 1000 --interval 2.0
        '''
    )
    
    parser.add_argument('--sessions', type=int, default=10,
                        help='Number of concurrent player sessions (default: 10)')
    parser.add_argument('--events', type=int, default=20,
                        help='Number of events per session (default: 20)')
    parser.add_argument('--interval', type=float, default=1.0,
                        help='Seconds between events (default: 1.0)')
    parser.add_argument('--endpoint', type=str,
                        help='Event Hubs endpoint URL')
    parser.add_argument('--api-key', type=str,
                        help='API key for authentication')
    parser.add_argument('--output', type=str,
                        help='Output JSON file for generated events')
    
    args = parser.parse_args()
    
    # Create simulator
    simulator = TelemetrySimulator(
        event_hub_endpoint=args.endpoint,
        api_key=args.api_key
    )
    
    # Run simulation
    simulator.simulate_sessions(
        num_sessions=args.sessions,
        events_per_session=args.events,
        event_interval=args.interval,
        output_file=args.output
    )


if __name__ == '__main__':
    main()
