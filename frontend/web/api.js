const EXAMS = {
  'SSC CGL Tier 1': { correct: 2, wrong: 0.5, subjects: [['reasoning', 'Reasoning', 50], ['gs', 'GS', 50], ['maths', 'Maths', 50], ['english', 'English', 50]] },
  'SSC CGL Tier 2': { correct: 3, wrong: 1, subjects: [['maths', 'Maths', 90], ['reasoning', 'Reasoning', 90], ['english', 'English', 135], ['gs', 'GS', 75]] },
  'SSC CHSL Tier 1': { correct: 2, wrong: 0.5, subjects: [['reasoning', 'Reasoning', 50], ['gs', 'GS', 50], ['maths', 'Maths', 50], ['english', 'English', 50]] },
  'SSC CHSL Tier 2': { correct: 3, wrong: 1, subjects: [['maths', 'Maths', 90], ['reasoning', 'Reasoning', 90], ['english', 'English', 120], ['gs', 'GS', 60]] },
  'SSC JE Paper 1': { correct: 1, wrong: 0.25, subjects: [['reasoning', 'Reasoning', 50], ['gs', 'GS', 50], ['technical', 'Technical', 100]] },
  'SSC JE Paper 2': { correct: 3, wrong: 1, subjects: [['technical', 'Technical', 300]] }
};

const subjectsOf = exam => EXAMS[exam].subjects;

const toRecord = test => ({
  exam: test.exam,
  label: test.label,
  date: test.date,
  createdAt: new Date(test.at).toISOString(),
  version: test.version,
  subjects: Object.fromEntries(subjectsOf(test.exam).map(([key]) => [key, {
    marks: test[key].m,
    correct: test[key].c,
    wrong: test[key].w
  }]))
});

const fromRecord = record => ({
  id: record.id,
  exam: record.exam,
  label: record.label,
  date: record.date,
  at: Date.parse(record.createdAt),
  version: record.version,
  ...Object.fromEntries(subjectsOf(record.exam).map(([key]) => {
    const { marks, correct, wrong } = record.subjects[key] ?? { marks: 0, correct: 0, wrong: 0 };
    return [key, { m: marks, c: correct, w: wrong }];
  }))
});

const request = async (method, path, body) => {
  let response;
  try {
    response = await fetch('/api/tests' + path, {
      method,
      headers: body && { 'Content-Type': 'application/json' },
      body: body && JSON.stringify(body)
    });
  } catch {
    throw new Error('Your results could not be reached. Quit PrepTrack, open it again, then retry.');
  }
  const result = await response.json();
  if (!response.ok) throw new Error(result.error);
  return result;
};

const api = {
  list: async () => (await request('GET', '')).map(fromRecord),
  save: async test => fromRecord(await request('PUT', '/' + test.id, toRecord(test))),
  remove: id => request('DELETE', '/' + id)
};
