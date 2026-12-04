CREATE TABLE workspaces (
  id TEXT PRIMARY KEY NOT NULL,
  slack_team_id TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE users (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  slack_user_id TEXT NOT NULL,
  display_name TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (workspace_id, id),
  UNIQUE (workspace_id, slack_user_id)
);

CREATE TABLE groups (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  name TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (workspace_id, id)
);

CREATE TABLE group_members (
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  group_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (workspace_id, group_id, user_id),
  FOREIGN KEY (workspace_id, group_id) REFERENCES groups(workspace_id, id),
  FOREIGN KEY (workspace_id, user_id) REFERENCES users(workspace_id, id)
);

CREATE TABLE surveys (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  title TEXT NOT NULL,
  created_by TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published', 'closed')),
  deadline_at TEXT NOT NULL,
  spreadsheet_id TEXT NOT NULL,
  published_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (workspace_id, id),
  FOREIGN KEY (workspace_id, created_by) REFERENCES users(workspace_id, id)
);

CREATE TABLE survey_versions (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  version_number INTEGER NOT NULL CHECK (version_number > 0),
  form_json TEXT NOT NULL CHECK (json_valid(form_json)),
  created_by TEXT NOT NULL,
  created_at TEXT NOT NULL,
  UNIQUE (workspace_id, id),
  UNIQUE (workspace_id, survey_id, id),
  UNIQUE (workspace_id, survey_id, version_number),
  FOREIGN KEY (workspace_id, survey_id) REFERENCES surveys(workspace_id, id),
  FOREIGN KEY (workspace_id, created_by) REFERENCES users(workspace_id, id)
);

CREATE TABLE survey_recipients (
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  added_at TEXT NOT NULL,
  added_by TEXT NOT NULL,
  removed_at TEXT,
  removed_by TEXT,
  PRIMARY KEY (workspace_id, survey_id, user_id),
  CHECK ((is_active = 1 AND removed_at IS NULL AND removed_by IS NULL) OR
         (is_active = 0 AND removed_at IS NOT NULL AND removed_by IS NOT NULL)),
  FOREIGN KEY (workspace_id, survey_id) REFERENCES surveys(workspace_id, id),
  FOREIGN KEY (workspace_id, user_id) REFERENCES users(workspace_id, id),
  FOREIGN KEY (workspace_id, added_by) REFERENCES users(workspace_id, id),
  FOREIGN KEY (workspace_id, removed_by) REFERENCES users(workspace_id, id)
);

CREATE TABLE survey_recipient_events (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  action TEXT NOT NULL CHECK (action IN ('added', 'removed')),
  performed_by TEXT NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (workspace_id, survey_id, user_id) REFERENCES survey_recipients(workspace_id, survey_id, user_id),
  FOREIGN KEY (workspace_id, performed_by) REFERENCES users(workspace_id, id)
);

CREATE TABLE responses (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  first_submitted_at TEXT NOT NULL,
  last_submitted_at TEXT NOT NULL,
  reminder_count_at_first_submission INTEGER NOT NULL CHECK (reminder_count_at_first_submission BETWEEN 0 AND 3),
  UNIQUE (workspace_id, id),
  UNIQUE (workspace_id, survey_id, id),
  UNIQUE (workspace_id, survey_id, user_id),
  FOREIGN KEY (workspace_id, survey_id, user_id) REFERENCES survey_recipients(workspace_id, survey_id, user_id)
);

CREATE TABLE response_revisions (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  response_id TEXT NOT NULL,
  survey_version_id TEXT NOT NULL,
  answers_json TEXT NOT NULL CHECK (json_valid(answers_json)),
  submitted_at TEXT NOT NULL,
  UNIQUE (workspace_id, id),
  UNIQUE (workspace_id, response_id, id),
  FOREIGN KEY (workspace_id, survey_id, response_id) REFERENCES responses(workspace_id, survey_id, id),
  FOREIGN KEY (workspace_id, survey_id, survey_version_id) REFERENCES survey_versions(workspace_id, survey_id, id)
);

CREATE TABLE reminders (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  survey_id TEXT NOT NULL,
  position INTEGER NOT NULL CHECK (position BETWEEN 1 AND 3),
  days_before_deadline INTEGER NOT NULL CHECK (days_before_deadline >= 0),
  slack_channel_id TEXT NOT NULL,
  message TEXT NOT NULL,
  scheduled_at TEXT NOT NULL,
  sent_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (workspace_id, id),
  UNIQUE (workspace_id, survey_id, position),
  FOREIGN KEY (workspace_id, survey_id) REFERENCES surveys(workspace_id, id)
);

CREATE TABLE reminder_attempts (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  reminder_id TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('succeeded', 'failed')),
  attempted_at TEXT NOT NULL,
  error_message TEXT,
  FOREIGN KEY (workspace_id, reminder_id) REFERENCES reminders(workspace_id, id)
);

CREATE TABLE sheet_sync_jobs (
  id TEXT PRIMARY KEY NOT NULL,
  workspace_id TEXT NOT NULL REFERENCES workspaces(id),
  response_id TEXT NOT NULL,
  response_revision_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'succeeded', 'failed')),
  attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
  last_error TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (workspace_id, response_id, response_revision_id) REFERENCES response_revisions(workspace_id, response_id, id),
  UNIQUE (workspace_id, response_revision_id)
);

CREATE INDEX idx_group_members_user ON group_members(workspace_id, user_id);
CREATE INDEX idx_survey_recipients_user ON survey_recipients(workspace_id, user_id, is_active);
CREATE INDEX idx_survey_recipient_events_recipient ON survey_recipient_events(workspace_id, survey_id, user_id);
CREATE INDEX idx_response_revisions_response ON response_revisions(workspace_id, response_id, submitted_at);
CREATE INDEX idx_reminders_scheduled ON reminders(sent_at, scheduled_at);
CREATE INDEX idx_reminders_survey ON reminders(workspace_id, survey_id);
CREATE INDEX idx_reminder_attempts_reminder ON reminder_attempts(workspace_id, reminder_id);
CREATE INDEX idx_sheet_sync_jobs_status ON sheet_sync_jobs(status, updated_at);
