CREATE TABLE whitelist (
  code TEXT PRIMARY KEY,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
--> statement-breakpoint
CREATE TABLE donation (
  transaction_id TEXT PRIMARY KEY,
  code TEXT NOT NULL REFERENCES whitelist(code),
  amount INTEGER NOT NULL CHECK (amount > 0),
  received_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
