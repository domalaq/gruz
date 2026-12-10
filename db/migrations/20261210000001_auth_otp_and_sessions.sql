-- migrate:up

-- Allow passwordless OTP and driver accounts
ALTER TABLE users
  ALTER COLUMN password_hash DROP NOT NULL;

-- Hashed 6-digit OTP challenges for SMS, WhatsApp, and Email verification
CREATE TABLE otp_challenges (
  id           UUID PRIMARY KEY DEFAULT uuidv7(),
  target       TEXT NOT NULL,
  channel      TEXT NOT NULL CHECK (channel IN ('sms', 'whatsapp', 'email')),
  purpose      TEXT NOT NULL CHECK (purpose IN (
    'login', 'register', 'verify_phone', 'verify_email', 'driver_invite', 'safe_payout'
  )),
  code_hash    CHAR(64) NOT NULL,
  attempts     SMALLINT NOT NULL DEFAULT 0,
  max_attempts SMALLINT NOT NULL DEFAULT 5,
  expires_at   TIMESTAMPTZ NOT NULL,
  consumed_at  TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_otp_target_active ON otp_challenges (target, purpose, created_at DESC)
  WHERE consumed_at IS NULL;

-- Revocable user sessions with rotating refresh tokens (Spec Section 25.1)
CREATE TABLE user_sessions (
  id                 UUID PRIMARY KEY DEFAULT uuidv7(),
  user_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  refresh_token_hash CHAR(64) UNIQUE NOT NULL,
  device_label       TEXT NOT NULL DEFAULT 'Web Browser',
  expires_at         TIMESTAMPTZ NOT NULL,
  revoked_at         TIMESTAMPTZ,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_used_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_user_sessions_user ON user_sessions (user_id, created_at DESC);

-- migrate:down
DROP TABLE IF EXISTS user_sessions;
DROP TABLE IF EXISTS otp_challenges;
ALTER TABLE users
  ALTER COLUMN password_hash SET NOT NULL;
