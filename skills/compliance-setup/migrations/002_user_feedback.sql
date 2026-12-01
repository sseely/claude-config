-- Post-session star rating (1–5) with optional comment, one per user per session.
-- ADAPT: poll_id links a rating to your session/item table. The FK is optional:
-- to enforce it, append `REFERENCES <your_table>(id) ON DELETE SET NULL` to the
-- poll_id line (that table must already exist). Rename poll_id to match your
-- session/item column here, in the index below, and in routes_feedback.ts.
CREATE TABLE IF NOT EXISTS user_feedback (
  id           UUID    PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID    REFERENCES users(id) ON DELETE CASCADE,
  poll_id      UUID,   -- ADAPT: optional FK, e.g. REFERENCES polls(id) ON DELETE SET NULL
  rating       INTEGER CHECK (rating BETWEEN 1 AND 5),
  comment      TEXT,
  submitted_at TIMESTAMPTZ DEFAULT NOW()
);

-- Prevent duplicate ratings for the same session item (null poll_id = general feedback).
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_feedback_user_poll
  ON user_feedback (user_id, poll_id)
  WHERE poll_id IS NOT NULL;
