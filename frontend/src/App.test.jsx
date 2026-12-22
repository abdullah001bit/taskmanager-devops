import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, test, vi } from 'vitest'

import App from './App.jsx'

let tasks
let failWrites

beforeEach(() => {
  failWrites = false
  tasks = [{ id: 1, title: 'Write chart', description: '', status: 'todo', created_at: '2026-01-15T12:00:00Z' }]
  vi.stubGlobal(
    'fetch',
    vi.fn(async (path, { method = 'GET', body } = {}) => {
      if (path === '/api/version') return Response.json({ version: '1.2.3' })
      if (method === 'GET') return Response.json(tasks)
      if (failWrites) return new Response('', { status: 500 })
      if (method === 'DELETE') return new Response(null, { status: 204 })
      const sent = JSON.parse(body)
      return Response.json(method === 'POST' ? { ...tasks[0], id: 2, ...sent } : { ...tasks[0], ...sent })
    }),
  )
})

const column = (name) => within(screen.getByRole('region', { name }))

test('shows tasks in their column and the running version', async () => {
  render(<App />)
  await screen.findByText('Write chart')
  expect(column('To do').getByText('Write chart')).toBeInTheDocument()
  expect(screen.getByText('15 Jan 2026')).toBeInTheDocument()
  expect(screen.getByText('Version 1.2.3')).toBeInTheDocument()
})

test('adds a task and clears the form', async () => {
  render(<App />)
  await screen.findByText('Write chart')
  await userEvent.type(screen.getByLabelText('Title'), 'Deploy')
  await userEvent.click(screen.getByRole('button', { name: 'Add task' }))
  expect(await column('To do').findByText('Deploy')).toBeInTheDocument()
  expect(screen.getByLabelText('Title')).toHaveValue('')
})

test('moves a task to another column', async () => {
  render(<App />)
  await userEvent.selectOptions(await screen.findByLabelText('Status of Write chart'), 'done')
  expect(await column('Done').findByText('Write chart')).toBeInTheDocument()
})

test('deletes a task', async () => {
  render(<App />)
  await userEvent.click(await screen.findByRole('button', { name: 'Delete Write chart' }))
  await vi.waitFor(() => expect(screen.queryByText('Write chart')).not.toBeInTheDocument())
})

test('keeps the task and shows an error when a write fails', async () => {
  render(<App />)
  await screen.findByText('Write chart')
  failWrites = true
  await userEvent.click(screen.getByRole('button', { name: 'Delete Write chart' }))
  expect(await screen.findByRole('alert')).toHaveTextContent('Could not delete the task')
  expect(screen.getByText('Write chart')).toBeInTheDocument()
})
