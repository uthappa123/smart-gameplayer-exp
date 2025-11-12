'use client'

import { useState, useEffect } from 'react'
import DashboardLayout from '@/components/layout/DashboardLayout'
import QoEOverview from '@/components/dashboard/QoEOverview'
import RegionalMetrics from '@/components/dashboard/RegionalMetrics'
import RealtimeChart from '@/components/dashboard/RealtimeChart'
import IncidentBoard from '@/components/dashboard/IncidentBoard'
import PlayerActivity from '@/components/dashboard/PlayerActivity'

export default function DashboardPage() {
  const [isLoading, setIsLoading] = useState(true)

  useEffect(() => {
    // Simulate initial data load
    setTimeout(() => setIsLoading(false), 1000)
  }, [])

  return (
    <DashboardLayout>
      <div className="space-y-6">
        {/* Page Header */}
        <div className="flex items-center justify-between">
          <div>
            <h1 className="text-3xl font-bold text-gray-900 dark:text-white">
              LiveOps Dashboard
            </h1>
            <p className="text-gray-600 dark:text-gray-400 mt-1">
              Real-time player experience monitoring
            </p>
          </div>
          <div className="flex items-center space-x-2">
            <div className="flex items-center space-x-2 px-4 py-2 bg-green-50 dark:bg-green-900/20 rounded-lg">
              <div className="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
              <span className="text-sm font-medium text-green-700 dark:text-green-400">
                Live
              </span>
            </div>
          </div>
        </div>

        {/* QoE Overview Cards */}
        <QoEOverview isLoading={isLoading} />

        {/* Main Content Grid */}
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          {/* Real-time QoE Chart - Takes 2 columns */}
          <div className="lg:col-span-2">
            <RealtimeChart isLoading={isLoading} />
          </div>

          {/* Player Activity */}
          <div className="lg:col-span-1">
            <PlayerActivity isLoading={isLoading} />
          </div>
        </div>

        {/* Regional Metrics */}
        <RegionalMetrics isLoading={isLoading} />

        {/* Incident Board */}
        <IncidentBoard isLoading={isLoading} />
      </div>
    </DashboardLayout>
  )
}
