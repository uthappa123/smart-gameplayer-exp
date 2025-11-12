'use client'

import { Globe, TrendingUp, TrendingDown } from 'lucide-react'

interface RegionalMetricsProps {
  isLoading: boolean
}

interface RegionData {
  region: string
  qoe: number
  latency: number
  players: string
  trend: number
  status: 'healthy' | 'warning' | 'critical'
}

const regions: RegionData[] = [
  { region: 'US East', qoe: 82, latency: 28, players: '342K', trend: 2.5, status: 'healthy' },
  { region: 'US West', qoe: 79, latency: 35, players: '298K', trend: -1.2, status: 'healthy' },
  { region: 'EU West', qoe: 75, latency: 42, players: '215K', trend: -3.8, status: 'warning' },
  { region: 'Asia Pacific', qoe: 71, latency: 58, players: '189K', trend: -5.2, status: 'warning' },
  { region: 'South America', qoe: 68, latency: 72, players: '92K', trend: -8.1, status: 'critical' },
  { region: 'Middle East', qoe: 77, latency: 45, players: '78K', trend: 1.8, status: 'healthy' },
]

export default function RegionalMetrics({ isLoading }: RegionalMetricsProps) {
  if (isLoading) {
    return (
      <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
        <div className="skeleton h-6 w-48 mb-6 rounded"></div>
        <div className="space-y-4">
          {[1, 2, 3].map(i => (
            <div key={i} className="skeleton h-20 w-full rounded"></div>
          ))}
        </div>
      </div>
    )
  }

  const getStatusColor = (status: RegionData['status']) => {
    switch (status) {
      case 'healthy':
        return 'bg-green-100 dark:bg-green-900/20 text-green-800 dark:text-green-400'
      case 'warning':
        return 'bg-yellow-100 dark:bg-yellow-900/20 text-yellow-800 dark:text-yellow-400'
      case 'critical':
        return 'bg-red-100 dark:bg-red-900/20 text-red-800 dark:text-red-400'
    }
  }

  return (
    <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-xl font-bold text-gray-900 dark:text-white flex items-center">
          <Globe className="w-5 h-5 mr-2" />
          Regional Performance
        </h2>
      </div>
      
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {regions.map((region) => (
          <div
            key={region.region}
            className="p-4 rounded-lg border border-gray-200 dark:border-gray-700 hover:shadow-md transition-shadow"
          >
            <div className="flex items-center justify-between mb-3">
              <h3 className="font-semibold text-gray-900 dark:text-white">{region.region}</h3>
              <span className={`px-2 py-1 text-xs font-medium rounded-full ${getStatusColor(region.status)}`}>
                {region.status}
              </span>
            </div>
            
            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <span className="text-sm text-gray-600 dark:text-gray-400">QoE Score</span>
                <div className="flex items-center">
                  <span className="font-semibold text-gray-900 dark:text-white mr-2">{region.qoe}</span>
                  {region.trend > 0 ? (
                    <TrendingUp className="w-4 h-4 text-green-500" />
                  ) : (
                    <TrendingDown className="w-4 h-4 text-red-500" />
                  )}
                </div>
              </div>
              
              <div className="flex items-center justify-between">
                <span className="text-sm text-gray-600 dark:text-gray-400">P50 Latency</span>
                <span className="font-semibold text-gray-900 dark:text-white">{region.latency}ms</span>
              </div>
              
              <div className="flex items-center justify-between">
                <span className="text-sm text-gray-600 dark:text-gray-400">Active Players</span>
                <span className="font-semibold text-gray-900 dark:text-white">{region.players}</span>
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  )
}
