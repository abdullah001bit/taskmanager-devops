async function request(path, options = {}) {
  const response = await fetch(`/api${path}`, {
    ...options,
    headers: { 'Content-Type': 'application/json' },
  })
  if (!response.ok) throw new Error(`Request failed with status ${response.status}`)
  return response.status === 204 ? null : response.json()
}

export const listTasks = () => request('/tasks')
export const createTask = (task) =>
  request('/tasks', { method: 'POST', body: JSON.stringify(task) })
export const updateTask = (id, changes) =>
  request(`/tasks/${id}`, { method: 'PATCH', body: JSON.stringify(changes) })
export const deleteTask = (id) => request(`/tasks/${id}`, { method: 'DELETE' })
export const getVersion = () => request('/version')
