'use client'

import { useState, useEffect } from 'react'
import { LineChart, Line, XAxis, YAxis, CartesianGrid, Tooltip, Legend, ResponsiveContainer } from 'recharts'

interface RealtimeChartProps {
  isLoading: boolean
}

// Generate mock real-time data
const generateMockData = () => {
  const now = new Date()
  return Array.from({ length: 20 }, (_, i) => {
    const time = new Date(now.getTime() - (20 - i) * 60000)
    return {
      time: time.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' }),
      qoe: Math.floor(Math.random() * 20) + 70,
      p50Latency: Math.floor(Math.random() * 20) + 25,
      p95Latency: Math.floor(Math.random() * 30) + 40,
      fps: Math.floor(Math.random() * 10) + 55,
    }
  })
}

export default function RealtimeChart({ isLoading }: RealtimeChartProps) {
  const [data, setData] = useState(generateMockData())

  useEffect(() => {
    // Simulate real-time updates every 5 seconds
    const interval = setInterval(() => {
      setData(prevData => {
        const newData = [...prevData.slice(1)]
        const now = new Date()
        newData.push({
          time: now.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' }),
          qoe: Math.floor(Math.random() * 20) + 70,
          p50Latency: Math.floor(Math.random() * 20) + 25,
          p95Latency: Math.floor(Math.random() * 30) + 40,
          fps: Math.floor(Math.random() * 10) + 55,
        })
        return newData
      })
    }, 5000)

    return () => clearInterval(interval)
  }, [])

  if (isLoading) {
    return (
      <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
        <div className="skeleton h-6 w-40 mb-6 rounded"></div>
        <div className="skeleton h-80 w-full rounded"></div>
      </div>
    )
  }

  return (
    <div className="bg-white dark:bg-gray-800 p-6 rounded-xl border border-gray-200 dark:border-gray-700">
      <div className="flex items-center justify-between mb-6">
        <h2 className="text-xl font-bold text-gray-900 dark:text-white">Real-Time QoE Metrics</h2>
        <div className="flex items-center space-x-2">
          <div className="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
          <span className="text-sm text-gray-600 dark:text-gray-400">Live Updates</span>
        </div>
      </div>
      <ResponsiveContainer width="100%" height={320}>
        <LineChart data={data}>
          <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.1} />
          <XAxis 
            dataKey="time" 
            stroke="#9CA3AF"
            tick={{ fill: '#9CA3AF', fontSize: 12 }}
          />
          <YAxis 
            stroke="#9CA3AF"
            tick={{ fill: '#9CA3AF', fontSize: 12 }}
          />
          <Tooltip 
            contentStyle={{ 
              backgroundColor: '#1F2937', 
              border: 'none',
              borderRadius: '8px',
              color: '#fff'
            }}
          />
          <Legend />
          <Line 
            type="monotone" 
            dataKey="qoe" 
            stroke="#10B981" 
            strokeWidth={2}
            name="QoE Score"
            dot={false}
          />
          <Line 
            type="monotone" 
            dataKey="p50Latency" 
            stroke="#3B82F6" 
            strokeWidth={2}
            name="P50 Latency (ms)"
            dot={false}
          />
          <Line 
            type="monotone" 
            dataKey="p95Latency" 
            stroke="#EF4444" 
            strokeWidth={2}
            name="P95 Latency (ms)"
            dot={false}
          />
        </LineChart>
      </ResponsiveContainer>
    </div>
  )
}
