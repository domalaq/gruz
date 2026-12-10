-- migrate:up

-- Internal Sales CRM for Gruz.com managers (Spec Section 24)
CREATE TABLE crm_leads (
  id                UUID PRIMARY KEY DEFAULT uuidv7(),
  company_name      TEXT NOT NULL,
  bin_iin           VARCHAR(12),
  segment           TEXT NOT NULL CHECK (segment IN ('shipper', 'carrier', 'forwarder', 'broker')),
  industry          TEXT NOT NULL DEFAULT 'Логистика',
  contact_name      TEXT NOT NULL,
  phone             TEXT NOT NULL,
  email             TEXT,
  stage             TEXT NOT NULL DEFAULT 'new' CHECK (stage IN (
    'new', 'contacted', 'proposal_sent', 'negotiation', 'won', 'lost'
  )),
  manager_name      TEXT NOT NULL DEFAULT 'Менеджер ГРУЗ.КОМ',
  organization_id   UUID REFERENCES organizations(id),
  proposal_summary  TEXT,
  next_action_at    TIMESTAMPTZ,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_crm_leads_stage ON crm_leads (stage, created_at DESC);

CREATE TABLE crm_activities (
  id                UUID PRIMARY KEY DEFAULT uuidv7(),
  lead_id           UUID NOT NULL REFERENCES crm_leads(id) ON DELETE CASCADE,
  activity_kind     TEXT NOT NULL CHECK (activity_kind IN ('call', 'meeting', 'email', 'proposal', 'note')),
  body              TEXT NOT NULL,
  actor_name        TEXT NOT NULL,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_crm_activities_lead ON crm_activities (lead_id, created_at DESC);

-- migrate:down
DROP TABLE IF EXISTS crm_activities;
DROP TABLE IF EXISTS crm_leads;
