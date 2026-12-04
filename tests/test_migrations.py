import sqlite3
import unittest
from pathlib import Path


MIGRATIONS = Path(__file__).resolve().parents[1] / 'migrations'
NOW = '2026-12-04T00:00:00Z'


class InitialSchemaTest(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(':memory:')
        self.db.execute('PRAGMA foreign_keys = ON')
        for migration in sorted(MIGRATIONS.glob('*.sql')):
            self.db.executescript(migration.read_text(encoding='utf-8'))
        self.addCleanup(self.db.close)
        self.db.executemany('INSERT INTO workspaces VALUES (?, ?, ?, 1, ?, ?)', [
            ('w1', 'T1', 'One', NOW, NOW), ('w2', 'T2', 'Two', NOW, NOW),
        ])
        self.db.executemany('INSERT INTO users VALUES (?, ?, ?, ?, 1, ?, ?)', [
            ('u1', 'w1', 'U1', 'One', NOW, NOW), ('u2', 'w2', 'U2', 'Two', NOW, NOW),
        ])
        self.db.execute('INSERT INTO surveys VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                        ('s1', 'w1', 'Survey', 'u1', 'published', NOW, 'sheet', NOW, NOW, NOW))
        self.db.execute('INSERT INTO survey_versions VALUES (?, ?, ?, ?, ?, ?, ?)',
                        ('v1', 'w1', 's1', 1, '{}', 'u1', NOW))
        self.db.execute('INSERT INTO survey_recipients VALUES (?, ?, ?, 1, ?, ?, NULL, NULL)',
                        ('w1', 's1', 'u1', NOW, 'u1'))
        self.db.execute('INSERT INTO responses VALUES (?, ?, ?, ?, ?, ?, ?)',
                        ('r1', 'w1', 's1', 'u1', NOW, NOW, 0))
        self.db.execute('INSERT INTO response_revisions VALUES (?, ?, ?, ?, ?, ?, ?)',
                        ('rev1', 'w1', 's1', 'r1', 'v1', '{}', NOW))

    def test_thirteen_tables_and_workspace_columns(self):
        tables = self.db.execute("SELECT name FROM sqlite_master WHERE type = 'table'").fetchall()
        self.assertEqual(len(tables), 13)
        for (table,) in tables:
            if table != 'workspaces':
                columns = self.db.execute(f'PRAGMA table_info("{table}")').fetchall()
                self.assertTrue(any(col[1] == 'workspace_id' and col[3] for col in columns), table)
        self.assertEqual(self.db.execute('PRAGMA foreign_key_check').fetchall(), [])

    def test_workspace_and_recipient_constraints(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO survey_recipients VALUES (?, ?, ?, 1, ?, ?, NULL, NULL)',
                            ('w1', 's1', 'u2', NOW, 'u1'))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO responses VALUES (?, ?, ?, ?, ?, ?, ?)',
                            ('r2', 'w1', 's1', 'u2', NOW, NOW, 0))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO responses VALUES (?, ?, ?, ?, ?, ?, ?)',
                            ('r2', 'w1', 's1', 'u1', NOW, NOW, 0))

    def test_revision_must_match_survey_and_valid_json(self):
        self.db.execute('INSERT INTO surveys VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                        ('s2', 'w1', 'Other', 'u1', 'draft', NOW, 'sheet', None, NOW, NOW))
        self.db.execute('INSERT INTO survey_versions VALUES (?, ?, ?, ?, ?, ?, ?)',
                        ('v2', 'w1', 's2', 1, '{}', 'u1', NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO response_revisions VALUES (?, ?, ?, ?, ?, ?, ?)',
                            ('rev2', 'w1', 's1', 'r1', 'v2', '{}', NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO response_revisions VALUES (?, ?, ?, ?, ?, ?, ?)',
                            ('rev2', 'w1', 's1', 'r1', 'v1', 'invalid', NOW))

    def test_reminder_limit_and_count(self):
        for position in range(1, 4):
            self.db.execute('INSERT INTO reminders VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                            (f'm{position}', 'w1', 's1', position, position, 'C1', 'text', NOW, None, NOW, NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO reminders VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                            ('m4', 'w1', 's1', 4, 4, 'C1', 'text', NOW, None, NOW, NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('UPDATE responses SET reminder_count_at_first_submission = 4 WHERE id = ?', ('r1',))

    def test_sync_job_must_match_response_revision(self):
        self.db.execute('INSERT INTO sheet_sync_jobs VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                        ('job1', 'w1', 'r1', 'rev1', 'pending', 0, None, NOW, NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO sheet_sync_jobs VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                            ('job2', 'w2', 'r1', 'rev1', 'pending', 0, None, NOW, NOW))
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute('INSERT INTO sheet_sync_jobs VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                            ('job2', 'w1', 'r1', 'rev1', 'pending', 0, None, NOW, NOW))


if __name__ == '__main__':
    unittest.main()
