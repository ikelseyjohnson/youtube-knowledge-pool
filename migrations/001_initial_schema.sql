-- migrations/001_initial_schema.sql

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Channels table
CREATE TABLE channels (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  url VARCHAR(255) UNIQUE NOT NULL,
  name VARCHAR(255),
  description TEXT,
  max_videos INTEGER DEFAULT 50,
  last_scraped TIMESTAMP,
  processing_preferences JSONB,
  subscriber_count INTEGER,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- Videos table
CREATE TABLE videos (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  channel_id UUID REFERENCES channels(id) ON DELETE CASCADE,
  youtube_id VARCHAR(50) UNIQUE NOT NULL,
  title VARCHAR(500),
  description TEXT,
  duration INTEGER, -- seconds
  upload_date TIMESTAMP,
  view_count BIGINT,
  like_count INTEGER,
  comment_count INTEGER,
  category VARCHAR(100),
  tags TEXT[],
  transcript_path VARCHAR(500),
  transcript_source VARCHAR(20) DEFAULT 'auto', -- 'auto', 'manual', 'captions'
  language VARCHAR(10) DEFAULT 'en',
  processed_at TIMESTAMP,
  processing_status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'processing', 'completed', 'failed'
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- Transcripts table
CREATE TABLE transcripts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  video_id UUID REFERENCES videos(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  word_count INTEGER,
  quality_score DECIMAL(3,2),
  storage_path VARCHAR(500),
  created_at TIMESTAMP DEFAULT NOW()
);

-- Extractions table
CREATE TABLE extractions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  video_id UUID REFERENCES videos(id) ON DELETE CASCADE,
  extraction_data JSONB NOT NULL,
  storage_path VARCHAR(500),
  model_used VARCHAR(50),
  confidence_score DECIMAL(3,2),
  content_quality VARCHAR(20), -- 'high', 'medium', 'low'
  processing_cost DECIMAL(10,4),
  token_count INTEGER,
  extraction_date TIMESTAMP DEFAULT NOW()
);

-- Concepts table (flattened for efficient querying)
CREATE TABLE concepts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  extraction_id UUID REFERENCES extractions(id) ON DELETE CASCADE,
  video_id UUID REFERENCES videos(id) ON DELETE CASCADE,
  concept_id VARCHAR(50), -- 'c1', 'c2', etc from JSON
  principle TEXT NOT NULL,
  scope VARCHAR(100),
  supporting_details JSONB,
  subpoints JSONB,
  examples JSONB,
  supporting_quotes JSONB,
  practical_applications JSONB,
  confidence DECIMAL(3,2),
  timestamp_references INTEGER[],
  user_priority VARCHAR(10), -- 'high', 'medium', 'low'
  parent_concept_ref VARCHAR(100),
  child_concept_refs VARCHAR(100)[],
  related_concept_refs VARCHAR(100)[],
  created_at TIMESTAMP DEFAULT NOW()
);

-- Terminology table
CREATE TABLE terminology (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  extraction_id UUID REFERENCES extractions(id) ON DELETE CASCADE,
  video_id UUID REFERENCES videos(id) ON DELETE CASCADE,
  term_id VARCHAR(50), -- 't1', 't2', etc from JSON
  term VARCHAR(255) NOT NULL,
  definition TEXT NOT NULL,
  scope VARCHAR(100),
  related_concept_refs VARCHAR(100)[],
  created_at TIMESTAMP DEFAULT NOW()
);

-- Processing jobs table
CREATE TABLE processing_jobs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  job_type VARCHAR(50), -- 'transcript_extraction', 'knowledge_distillation', 'concept_consolidation'
  status VARCHAR(20) DEFAULT 'queued', -- 'queued', 'processing', 'completed', 'failed'
  video_ids UUID[],
  input_data JSONB,
  results_path VARCHAR(500),
  cost_breakdown JSONB,
  error_message TEXT,
  started_at TIMESTAMP,
  completed_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT NOW()
);

-- Usage metrics table
CREATE TABLE usage_metrics (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID,
  action_type VARCHAR(50), -- 'video_processed', 'search_query', 'export_generated'
  resource_type VARCHAR(50), -- 'vertex_ai', 'cloud_storage', 'cloud_tasks'
  cost DECIMAL(10,4),
  usage_details JSONB, -- tokens, storage bytes, etc.
  timestamp TIMESTAMP DEFAULT NOW()
);

-- Users table
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  email VARCHAR(255) UNIQUE NOT NULL,
  name VARCHAR(255),
  subscription_tier VARCHAR(20) DEFAULT 'free', -- 'free', 'pro', 'enterprise'
  usage_limits JSONB,
  preferences JSONB,
  total_cost DECIMAL(10,2) DEFAULT 0,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- User channels junction table
CREATE TABLE user_channels (
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  channel_id UUID REFERENCES channels(id) ON DELETE CASCADE,
  custom_settings JSONB,
  access_level VARCHAR(20) DEFAULT 'read', -- 'read', 'write', 'admin'
  created_at TIMESTAMP DEFAULT NOW(),
  PRIMARY KEY (user_id, channel_id)
);

-- Create indexes for performance
CREATE INDEX idx_videos_youtube_id ON videos(youtube_id);
CREATE INDEX idx_videos_channel_id ON videos(channel_id);
CREATE INDEX idx_videos_processing_status ON videos(processing_status);
CREATE INDEX idx_concepts_extraction_id ON concepts(extraction_id);
CREATE INDEX idx_concepts_video_id ON concepts(video_id);
CREATE INDEX idx_concepts_scope ON concepts(scope);
CREATE INDEX idx_terminology_extraction_id ON terminology(extraction_id);
CREATE INDEX idx_processing_jobs_status ON processing_jobs(status);
CREATE INDEX idx_usage_metrics_timestamp ON usage_metrics(timestamp);
CREATE INDEX idx_usage_metrics_user_id ON usage_metrics(user_id);

-- Add constraints
ALTER TABLE concepts ADD CONSTRAINT check_concept_id_format
  CHECK (concept_id ~ '^[a-z]\d+$');

ALTER TABLE terminology ADD CONSTRAINT check_term_id_format
  CHECK (term_id ~ '^[a-z]\d+$');

-- Create updated_at trigger function
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Add updated_at triggers
CREATE TRIGGER update_channels_updated_at BEFORE UPDATE ON channels
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_videos_updated_at BEFORE UPDATE ON videos
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
