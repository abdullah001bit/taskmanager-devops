// Browses and edits tasks through the ingress: 10 minutes of normal traffic, then a peak
// that makes the autoscaler add backend pods.
import { check, sleep } from 'k6'
import http from 'k6/http'

const BASE = __ENV.BASE_URL
const params = { headers: { 'Content-Type': 'application/json', Host: __ENV.HOST_HEADER } }

export const options = {
  stages: [
    { duration: '1m', target: 5 },
    { duration: '9m', target: 5 },
    { duration: '30s', target: 40 },
    { duration: '4m', target: 40 },
    { duration: '30s', target: 0 },
  ],
  thresholds: { http_req_failed: ['rate<0.01'] },
}

export default function () {
  const named = (name) => ({ ...params, tags: { name } })
  check(http.get(`${BASE}/api/tasks`, named('list')), { 'list is 200': (r) => r.status === 200 })

  if (Math.random() < 0.2) {
    const created = http.post(`${BASE}/api/tasks`, JSON.stringify({ title: 'load test' }), named('create'))
    if (check(created, { 'create is 201': (r) => r.status === 201 })) {
      const url = `${BASE}/api/tasks/${created.json('id')}`
      http.patch(url, JSON.stringify({ status: 'done' }), named('update'))
      http.del(url, null, named('delete'))
    }
  }
  sleep(0.3 + Math.random() * 0.4)
}
