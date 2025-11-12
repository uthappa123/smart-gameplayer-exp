'use client'

import { TrendingUp, TrendingDown, Activity, Users } from 'lucide-react'

interface QoEOverviewProps {
  isLoading: boolean
}

interface MetricCardProps {
  title: string
  value: string
  change: number
  icon: React.ReactNode
  color: 'green' | 'red' | 'blue' | 'purple'
  isLoading: boolean
}

const MetricCard = ({ title, value, change, icon, color, isLoading }: MetricCardProps) => {
  const colorClasses = {
    green: 'bg-green-50 dark:bg-green-900/20 text-green-600 dark:text-green-400',
    red: 'bg-red-50 dark:bg-red-900/20 text-red-600 dark:text-red-400',
    blue: 'bg-blue-50 dark:bg-blue-900/20 text-blue-600 dark:text-blue-400',
    purple: 'bg-purple-50 dark:bg-purple-900/20 text-purple-600 dark:text-purple-400',
  }

  if (isLoading) {
    return (
      <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
        <div className="skeleton h-4 w-24 mb-4 rounded"></div>
        <div className="skeleton h-8 w-32 mb-2 rounded"></div>
        <div className="skeleton h-3 w-20 rounded"></div>
      </div>
    )
  }

  return (
    <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700 hover:shadow-lg transition-shadow">
      <div className="flex items-center justify-between mb-4">
        <p className="text-sm font-medium text-gray-600 dark:text-gray-400">{title}</p>
        <div className={`p-2 rounded-lg ${colorClasses[color]}`}>
          {icon}
        </div>
      </div>
      <div className="flex items-baseline justify-between">
        <h3 className="text-3xl font-bold text-gray-900 dark:text-white">{value}</h3>
        <div className="flex items-center">
          {change > 0 ? (
            <TrendingUp className="w-4 h-4 text-green-500 mr-1" />
          ) : (
            <TrendingDown className="w-4 h-4 text-red-500 mr-1" />
          )}
          <span className={`text-sm font-medium ${change > 0 ? 'text-green-600' : 'text-red-600'}`}>
            {Math.abs(change)}%
          </span>
        </div>
      </div>
    </div>
  )
}

export default function QoEOverview({ isLoading }: QoEOverviewProps) {
  const metrics = [
    {
      title: 'Average QoE',
      value: '78.4',
      change: 3.2,
      icon: <Activity className="w-5 h-5" />,
      color: 'green' as const,
    },
    {
      title: 'Active Players',
      value: '1.2M',
      change: 8.5,
      icon: <Users className="w-5 h-5" />,
      color: 'blue' as const,
    },
    {
      title: 'P95 Latency',
      value: '45ms',
      change: -2.1,
      icon: <Activity className="w-5 h-5" />,
      color: 'purple' as const,
    },
    {
      title: 'Error Rate',
      value: '0.12%',
      change: -15.3,
      icon: <Activity className="w-5 h-5" />,
      color: 'green' as const,
    },
  ]

  return (
    <div className="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
      {metrics.map((metric) => (
        <MetricCard key={metric.title} {...metric} isLoading={isLoading} />
      ))}
    </div>
  )
}
