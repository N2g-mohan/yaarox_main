const url =
  'http://localhost:5000/api/challenges/tasks/6a92aeff162832f6da4341a5/verify';

const token = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6IjZhOTE3MDYxZmNjYTliMzI2NWE0MTU2MyIsImlhdCI6MTc4ODAxNTIzMCwiZXhwIjoxNzkwNjA3MjMwfQ.wf7MOcirzaWYGTgvX_BcgRPxH2lWFno0DedDpHDn2Ro';

const request = () =>
  fetch(url, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({}),
  }).then(async (res) => ({
    status: res.status,
    data: await res.json(),
  }));

const results = await Promise.all([
  request(),
  request(),
]);

console.dir(results, { depth: null });