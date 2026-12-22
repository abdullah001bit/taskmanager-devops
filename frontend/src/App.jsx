import { useEffect, useState } from 'react'

import * as api from './api.js'

const COLUMNS = [
  { status: 'todo', label: 'To do' },
  { status: 'in_progress', label: 'In progress' },
  { status: 'done', label: 'Done' },
]

const formatDate = (value) => new Date(value).toLocaleDateString('en-GB', { dateStyle: 'medium' })

function TaskCard({ task, onMove, onDelete }) {
  return (
    <li className="card">
      <h3>{task.title}</h3>
      {task.description && <p>{task.description}</p>}
      <p>
        Added <time dateTime={task.created_at}>{formatDate(task.created_at)}</time>
      </p>
      <div className="card-actions">
        <select
          aria-label={`Status of ${task.title}`}
          value={task.status}
          onChange={(event) => onMove(task.id, event.target.value)}
        >
          {COLUMNS.map(({ status, label }) => (
            <option key={status} value={status}>
              {label}
            </option>
          ))}
        </select>
        <button className="quiet" aria-label={`Delete ${task.title}`} onClick={() => onDelete(task.id)}>
          Delete
        </button>
      </div>
    </li>
  )
}

export default function App() {
  const [tasks, setTasks] = useState(null)
  const [version, setVersion] = useState('')
  const [title, setTitle] = useState('')
  const [description, setDescription] = useState('')
  const [error, setError] = useState('')

  useEffect(() => {
    api.listTasks().then(setTasks, () => setError('Could not load tasks. Reload to try again.'))
    api.getVersion().then((body) => setVersion(body.version), () => {})
  }, [])

  async function run(action, failureMessage) {
    setError('')
    try {
      await action()
    } catch {
      setError(failureMessage)
    }
  }

  function add(event) {
    event.preventDefault()
    run(async () => {
      const created = await api.createTask({ title, description })
      setTasks((current) => [created, ...(current ?? [])])
      setTitle('')
      setDescription('')
    }, 'Could not add the task. Try again.')
  }

  const move = (id, status) =>
    run(async () => {
      const updated = await api.updateTask(id, { status })
      setTasks((current) => current.map((task) => (task.id === id ? updated : task)))
    }, 'Could not update the task. Try again.')

  const remove = (id) =>
    run(async () => {
      await api.deleteTask(id)
      setTasks((current) => current.filter((task) => task.id !== id))
    }, 'Could not delete the task. Try again.')

  return (
    <main>
      <header>
        <h1>Task Manager</h1>
        {version && <span className="version">Version {version}</span>}
      </header>

      <form onSubmit={add}>
        <label>
          Title
          <input value={title} maxLength={200} required onChange={(e) => setTitle(e.target.value)} />
        </label>
        <label className="grow">
          Details (optional)
          <input
            value={description}
            maxLength={2000}
            onChange={(e) => setDescription(e.target.value)}
          />
        </label>
        <button disabled={!title.trim()}>Add task</button>
      </form>

      {error && <p role="alert">{error}</p>}
      {!tasks && !error && <p>Loading tasks…</p>}

      {tasks && (
        <div className="board">
          {COLUMNS.map(({ status, label }) => {
            const items = tasks.filter((task) => task.status === status)
            return (
              <section key={status} aria-label={label}>
                <h2>
                  {label} <span>{items.length}</span>
                </h2>
                {items.length === 0 && <p className="empty">No tasks here</p>}
                <ul>
                  {items.map((task) => (
                    <TaskCard key={task.id} task={task} onMove={move} onDelete={remove} />
                  ))}
                </ul>
              </section>
            )
          })}
        </div>
      )}
    </main>
  )
}
