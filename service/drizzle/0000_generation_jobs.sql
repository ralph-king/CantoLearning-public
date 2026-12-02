CREATE TABLE generation_jobs (
  id TEXT PRIMARY KEY NOT NULL,
  request_hash TEXT NOT NULL,
  request_json TEXT NOT NULL,
  response_id TEXT,
  status TEXT NOT NULL,
  reserved_micro INTEGER NOT NULL CHECK (reserved_micro >= 0),
  created_at TEXT NOT NULL,
  result_json TEXT,
  usage_json TEXT,
  message TEXT NOT NULL
);
