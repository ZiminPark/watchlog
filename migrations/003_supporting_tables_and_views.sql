-- Migration 003: Supporting Tables and Views
-- Created: 2025-01-17
-- Description: Adds supporting tables, views, and stored procedures

-- Score computation jobs/queue
CREATE TABLE IF NOT EXISTS score_computations (
    id INT PRIMARY KEY AUTO_INCREMENT,
    job_type ENUM('single', 'batch', 'refresh') NOT NULL COMMENT 'Type of computation job',
    entity_a_id INT NOT NULL COMMENT 'Primary entity',
    entity_b_id INT COMMENT 'Secondary entity (for pairwise)',
    algorithm_id INT NOT NULL COMMENT 'Algorithm to use',
    priority INT DEFAULT 100 COMMENT 'Job priority',
    status ENUM('queued', 'running', 'completed', 'failed', 'cancelled') DEFAULT 'queued' COMMENT 'Job status',
    scheduled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT 'When job was scheduled',
    started_at TIMESTAMP NULL COMMENT 'When job started',
    completed_at TIMESTAMP NULL COMMENT 'When job completed',
    error_message TEXT COMMENT 'Error message if failed',
    progress_percentage INT DEFAULT 0 COMMENT 'Progress (0-100)',
    retry_count INT DEFAULT 0 COMMENT 'Number of retries',
    max_retries INT DEFAULT 3 COMMENT 'Maximum retry attempts',
    metadata JSON COMMENT 'Job metadata',

    FOREIGN KEY (entity_a_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (entity_b_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id) ON DELETE RESTRICT,
    INDEX idx_score_computations_status (status),
    INDEX idx_score_computations_priority (priority),
    INDEX idx_score_computations_scheduled_at (scheduled_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Score status tracking
CREATE TABLE IF NOT EXISTS score_status_history (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL,
    old_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    new_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason VARCHAR(255),

    FOREIGN KEY (score_id) REFERENCES scores(id) ON DELETE CASCADE,
    INDEX idx_score_status_score (score_id),
    INDEX idx_score_status_changed_at (changed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Scoring performance metrics
CREATE TABLE IF NOT EXISTS scoring_metrics (
    id INT PRIMARY KEY AUTO_INCREMENT,
    algorithm_id INT NOT NULL,
    metric_date DATE NOT NULL,
    computation_count INT DEFAULT 0,
    avg_computation_time_ms INT DEFAULT 0,
    success_rate DECIMAL(5,4) DEFAULT 0.0000,
    metadata JSON,

    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id) ON DELETE CASCADE,
    INDEX idx_scoring_metrics_algorithm (algorithm_id),
    INDEX idx_scoring_metrics_date (metric_date),
    UNIQUE KEY unique_algorithm_date (algorithm_id, metric_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ==========================================
-- VIEWS FOR COMMON QUERIES
-- ==========================================

-- Drop views if they exist (for clean migration)
DROP VIEW IF EXISTS latest_scores;
DROP VIEW IF EXISTS score_trends;

-- Latest scores for each entity pair and algorithm
CREATE VIEW latest_scores AS
SELECT
    s.id,
    s.entity_a_id,
    s.entity_b_id,
    s.algorithm_id,
    s.score_value,
    s.score_normalized,
    s.computed_at,
    s.confidence,
    sa.name as algorithm_name,
    ea.name as entity_a_name,
    eb.name as entity_b_name
FROM scores s
JOIN scoring_algorithms sa ON s.algorithm_id = sa.id
JOIN entities ea ON s.entity_a_id = ea.id
LEFT JOIN entities eb ON s.entity_b_id = eb.id
WHERE s.computed_at = (
    SELECT MAX(computed_at)
    FROM scores s2
    WHERE s2.entity_a_id = s.entity_a_id
    AND s2.entity_b_id = s.entity_b_id
    AND s2.algorithm_id = s.algorithm_id
)
AND s.status = 'completed';

-- Score trends over time
CREATE VIEW score_trends AS
SELECT
    sh.score_id,
    sh.changed_at,
    sh.previous_score,
    sh.new_score,
    sh.change_reason,
    (sh.new_score - sh.previous_score) as score_change,
    ROUND((sh.new_score - sh.previous_score) / NULLIF(sh.previous_score, 0) * 100, 2) as percentage_change
FROM score_history sh
ORDER BY sh.changed_at DESC;

-- ==========================================
-- STORED PROCEDURES FOR COMMON OPERATIONS
-- ==========================================

-- Drop procedure if exists
DROP PROCEDURE IF EXISTS CalculateScore;

-- Calculate score for entity pair
DELIMITER //

CREATE PROCEDURE CalculateScore(
    IN p_entity_a_id INT,
    IN p_entity_b_id INT,
    IN p_algorithm_id INT
)
BEGIN
    DECLARE v_score DECIMAL(10,6) DEFAULT 0;
    DECLARE v_confidence DECIMAL(3,2) DEFAULT 1.00;
    DECLARE v_criteria_count INT DEFAULT 0;
    DECLARE v_score_id INT;

    -- Insert new score record with pending status
    INSERT INTO scores (entity_a_id, entity_b_id, algorithm_id, status)
    VALUES (p_entity_a_id, p_entity_b_id, p_algorithm_id, 'computing');

    SET v_score_id = LAST_INSERT_ID();

    -- Update status to computing
    UPDATE scores SET status = 'computing', computed_at = NOW() WHERE id = v_score_id;

    -- Calculate score based on algorithm rules
    -- This would contain the actual scoring logic
    -- For now, just a placeholder calculation

    -- Update the score record with computed values
    UPDATE scores
    SET
        score_value = v_score,
        score_normalized = LEAST(GREATEST(v_score / 100, 0), 1),
        confidence = v_confidence,
        status = 'completed',
        computed_at = NOW(),
        expires_at = DATE_ADD(NOW(), INTERVAL 24 HOUR)
    WHERE id = v_score_id;

    -- Insert score components (placeholder)
    INSERT INTO score_components (score_id, criteria_id, raw_value, weighted_value, contribution)
    SELECT v_score_id, id, 0.5, 0.5, 0.1 FROM scoring_criteria WHERE is_active = TRUE LIMIT 5;

END //

DELIMITER ;

-- ==========================================
-- TRIGGERS FOR AUTOMATION
-- ==========================================

-- Drop triggers if they exist
DROP TRIGGER IF EXISTS update_score_timestamp;
DROP TRIGGER IF EXISTS limit_score_history;

-- Update timestamp when scores are modified
CREATE TRIGGER update_score_timestamp
BEFORE UPDATE ON scores
FOR EACH ROW
SET NEW.updated_at = CURRENT_TIMESTAMP;

-- Archive old score history (keep last 100 entries per score)
CREATE TRIGGER limit_score_history
AFTER INSERT ON score_history
FOR EACH ROW
BEGIN
    DELETE FROM score_history
    WHERE score_id = NEW.score_id
    AND id NOT IN (
        SELECT id FROM (
            SELECT id FROM score_history
            WHERE score_id = NEW.score_id
            ORDER BY changed_at DESC
            LIMIT 100
        ) archived
    );
END;

-- ==========================================
-- SAMPLE DATA FOR TESTING
-- ==========================================

-- Insert sample entities
INSERT IGNORE INTO entities (entity_type_id, name, description, metadata) VALUES
(1, 'TechCorp Inc.', 'Technology solutions provider', '{"industry": "Technology", "size": "medium", "location": "Seoul"}'),
(1, 'Global Manufacturing Ltd.', 'Industrial manufacturing company', '{"industry": "Manufacturing", "size": "large", "location": "Busan"}'),
(2, 'AI Development Project', 'Artificial Intelligence research initiative', '{"sector": "Technology", "budget": "high", "timeline": "6_months"}');

-- Insert sample entity attributes
INSERT IGNORE INTO entity_attributes (entity_id, criteria_id, value_numeric, value_text, source)
SELECT e.id, c.id, 0.8, 'Seoul', 'manual'
FROM entities e, scoring_criteria c
WHERE e.name = 'TechCorp Inc.' AND c.name = 'same_region';

COMMIT;