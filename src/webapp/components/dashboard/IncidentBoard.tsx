'use client'

import { AlertTriangle, CheckCircle, Clock } from 'lucide-react'

interface IncidentBoardProps {
  isLoading: boolean
}

interface Incident {
  id: string
  title: string
  severity: 'critical' | 'warning' | 'info'
  status: 'active' | 'investigating' | 'resolved'
  region: string
  timestamp: string
  affectedPlayers: string
}

const incidents: Incident[] = [
  {
    id: '1',
    title: 'QoE degradation in EU West',
    severity: 'warning',
    status: 'investigating',
    region: 'EU West',
    timestamp: '5 min ago',
    affectedPlayers: '~15K',
  },
  {
    id: '2',
    title: 'High latency spike in South America',
    severity: 'critical',
    status: 'active',
    region: 'South America',
    timestamp: '12 min ago',
    affectedPlayers: '~42K',
  },
  {
    id: '3',
    title: 'Matchmaking delays resolved',
    severity: 'info',
    status: 'resolved',
    region: 'US East',
    timestamp: '1 hour ago',
    affectedPlayers: '~8K',
  },
]

export default function IncidentBoard({ isLoading }: IncidentBoardProps) {
  if (isLoading) {
    return (
      <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
        <div className="skeleton h-6 w-32 mb-6 rounded"></div>
        <div className="space-y-4">
          {[1, 2, 3].map(i => (
            <div key={i} className="skeleton h-16 w-full rounded"></div>
          ))}
        </div>
      </div>
    )
  }

  const getSeverityColor = (severity: Incident['severity']) => {
    switch (severity) {
      case 'critical':
        return 'bg-red-100 dark:bg-red-900/20 text-red-800 dark:text-red-400'
      case 'warning':
        return 'bg-yellow-100 dark:bg-yellow-900/20 text-yellow-800 dark:text-yellow-400'
      case 'info':
        return 'bg-blue-100 dark:bg-blue-900/20 text-blue-800 dark:text-blue-400'
    }
  }

  const getStatusIcon = (status: Incident['status']) => {
    switch (status) {
      case 'active':
        return <AlertTriangle className="w-4 h-4 text-red-500" />
      case 'investigating':
        return <Clock className="w-4 h-4 text-yellow-500" />
      case 'resolved':
        return <CheckCircle className="w-4 h-4 text-green-500" />
    }
  }

  return (
    <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-xl font-bold text-gray-900 dark:text-white">Active Incidents</h2>
        <span className="text-sm text-gray-600 dark:text-gray-400">
          {incidents.filter(i => i.status !== 'resolved').length} active
        </span>
      </div>

      <div className="space-y-4">
        {incidents.map((incident) => (
          <div
            key={incident.id}
            className="p-4 rounded-lg border border-gray-200 dark:border-gray-700 hover:shadow-md transition-shadow"
          >
            <div className="flex items-start justify-between">
              <div className="flex-1">
                <div className="flex items-center space-x-2 mb-2">
                  {getStatusIcon(incident.status)}
                  <h3 className="font-semibold text-gray-900 dark:text-white">{incident.title}</h3>
                </div>
                <div className="flex items-center space-x-4 text-sm text-gray-600 dark:text-gray-400">
                  <span>{incident.region}</span>
                  <span>•</span>
                  <span>{incident.affectedPlayers} players</span>
                  <span>•</span>
                  <span>{incident.timestamp}</span>
                </div>
              </div>
              <span className={`px-3 py-1 text-xs font-medium rounded-full ${getSeverityColor(incident.severity)}`}>
                {incident.severity}
              </span>
            </div>
          </div>
        ))}
      </div>
    </div>
  )
}
