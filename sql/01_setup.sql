-- Dropeo de la vainas inventadas antes just in case
DROP DATABASE IF EXISTS events_db;

-- Create database
CREATE DATABASE IF NOT EXISTS events_db;

-- Switch to database
USE events_db;

-- Create events table
CREATE TABLE events (
    timestamp DateTime,
    user_id UInt64,
    event_type String
) ENGINE = MergeTree()
ORDER BY (timestamp, user_id);

-- Insert sample events
INSERT INTO events VALUES
    ('2024-01-15 10:00:00', 1, 'click'),
    ('2024-01-15 10:05:00', 2, 'view'),
    ('2024-01-15 10:10:00', 1, 'click'),
    ('2024-01-15 10:15:00', 3, 'view');

-- Generate 1 million rows
INSERT INTO events
SELECT
    now() - (number * 60) as timestamp,
    number % 10000 as user_id,
    ['click', 'view', 'purchase'][number % 3 + 1] as event_type
FROM numbers(1_000_000);

-- Generate 1 billion rows (for performance testing)
INSERT INTO events
SELECT
    toDateTime('2024-01-01 00:00:00') + (number * 60) as timestamp,
    number % 1000000 as user_id,
    ['click', 'view', 'purchase'][number % 3 + 1] as event_type
FROM numbers(1_000_000_000);