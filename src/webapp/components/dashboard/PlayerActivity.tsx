'use client'

import { Users, TrendingUp } from 'lucide-react'

interface PlayerActivityProps {
  isLoading: boolean
}

interface ActivityData {
  time: string
  players: number
}

const activityData: ActivityData[] = [
  { time: '00:00', players: 450000 },
  { time: '04:00', players: 320000 },
  { time: '08:00', players: 580000 },
  { time: '12:00', players: 890000 },
  { time: '16:00', players: 1200000 },
  { time: '20:00', players: 1450000 },
  { time: 'Now', players: 1214000 },
]

export default function PlayerActivity({ isLoading }: PlayerActivityProps) {
  if (isLoading) {
    return (
      <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
        <div className="skeleton h-6 w-32 mb-6 rounded"></div>
        <div className="skeleton h-64 w-full rounded"></div>
      </div>
    )
  }

  const maxPlayers = Math.max(...activityData.map(d => d.players))

  return (
    <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-xl font-bold text-gray-900 dark:text-white flex items-center">
          <Users className="w-5 h-5 mr-2" />
          Player Activity
        </h2>
      </div>

      <div className="mb-6">
        <div className="flex items-baseline">
          <span className="text-3xl font-bold text-gray-900 dark:text-white">1.21M</span>
          <div className="flex items-center ml-2 text-green-600">
            <TrendingUp className="w-4 h-4 mr-1" />
            <span className="text-sm font-medium">8.5%</span>
          </div>
        </div>
        <p className="text-sm text-gray-600 dark:text-gray-400 mt-1">Active players right now</p>
      </div>

      <div className="space-y-3">
        {activityData.map((data, index) => (
          <div key={index}>
            <div className="flex items-center justify-between text-sm mb-1">
              <span className="text-gray-600 dark:text-gray-400">{data.time}</span>
              <span className="font-medium text-gray-900 dark:text-white">
                {(data.players / 1000000).toFixed(2)}M
              </span>
            </div>
            <div className="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
              <div
                className="bg-primary-600 h-2 rounded-full transition-all duration-300"
                style={{ width: `${(data.players / maxPlayers) * 100}%` }}
              />
            </div>
          </div>
        ))}
      </div>

      <div className="mt-6 p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
        <p className="text-sm text-blue-800 dark:text-blue-400">
          <strong>Peak Hours:</strong> Player activity typically peaks between 8 PM - 11 PM local time
        </p>
      </div>
    </div>
  )
}
