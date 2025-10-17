-- MySQL Schema for Scoring Results Storage
-- Designed for Proact V2 - Business Partner Matching System

-- ==========================================
-- CORE TABLES FOR SCORING SYSTEM
-- ==========================================

-- Entity types that can be scored
CREATE TABLE entity_types (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL UNIQUE COMMENT 'Entity type name (company, opportunity, user, etc.)',
    description TEXT COMMENT 'Description of the entity type',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_entity_types_name (name)
);

-- Insert default entity types
INSERT INTO entity_types (name, description) VALUES
('company', 'Business/company entities that can form partnerships'),
('opportunity', 'Business opportunities or projects'),
('user', 'Individual users in the system'),
('location', 'Geographic locations/regions');

-- Categories for scoring criteria
CREATE TABLE criteria_categories (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE COMMENT 'Category name (geographic, industry, financial, etc.)',
    description TEXT COMMENT 'Description of the category',
    weight DECIMAL(5,4) DEFAULT 1.0000 COMMENT 'Default weight for this category (0.0 to 1.0)',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_criteria_categories_name (name)
);

-- Insert default criteria categories
INSERT INTO criteria_categories (name, description, weight) VALUES
('geographic', 'Location and geographic proximity factors', 0.25),
('industry', 'Industry sector and specialization alignment', 0.30),
('financial', 'Financial stability and capacity indicators', 0.20),
('experience', 'Past performance and experience metrics', 0.15),
('cultural', 'Organizational culture and values alignment', 0.10);

-- Scoring algorithms/models
CREATE TABLE scoring_algorithms (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE COMMENT 'Algorithm name',
    description TEXT COMMENT 'Description of the scoring algorithm',
    version VARCHAR(20) NOT NULL COMMENT 'Algorithm version',
    is_active BOOLEAN DEFAULT TRUE COMMENT 'Whether this algorithm is currently active',
    config JSON COMMENT 'Algorithm-specific configuration parameters',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_scoring_algorithms_name (name),
    INDEX idx_scoring_algorithms_active (is_active)
);

-- Insert default scoring algorithms
INSERT INTO scoring_algorithms (name, description, version, config) VALUES
('partner_match_v1', 'Partner matching algorithm for business opportunities', '1.0',
 '{"type": "weighted_sum", "normalization": "min_max", "weights": {"geographic": 0.25, "industry": 0.30, "financial": 0.20, "experience": 0.15, "cultural": 0.10}}'),
('opportunity_scoring_v1', 'Opportunity relevance scoring for companies', '1.0',
 '{"type": "weighted_sum", "normalization": "z_score", "weights": {"industry": 0.40, "financial": 0.30, "experience": 0.20, "geographic": 0.10}}');

-- Individual scoring criteria/factors
CREATE TABLE scoring_criteria (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL COMMENT 'Criteria name',
    display_name VARCHAR(200) COMMENT 'Human-readable name for UI',
    description TEXT COMMENT 'Description of what this criteria measures',
    category_id INT NOT NULL COMMENT 'Reference to criteria_categories',
    data_type ENUM('numeric', 'categorical', 'boolean', 'text') NOT NULL DEFAULT 'numeric' COMMENT 'Type of data this criteria uses',
    weight DECIMAL(5,4) DEFAULT 1.0000 COMMENT 'Weight of this criteria (0.0 to 1.0)',
    min_value DECIMAL(10,4) COMMENT 'Minimum possible value',
    max_value DECIMAL(10,4) COMMENT 'Maximum possible value',
    unit VARCHAR(50) COMMENT 'Unit of measurement (km, years, $, etc.)',
    is_active BOOLEAN DEFAULT TRUE COMMENT 'Whether this criteria is currently active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (category_id) REFERENCES criteria_categories(id) ON DELETE RESTRICT,
    INDEX idx_scoring_criteria_category (category_id),
    INDEX idx_scoring_criteria_active (is_active),
    INDEX idx_scoring_criteria_name (name)
);

-- Insert default scoring criteria
INSERT INTO scoring_criteria (name, display_name, description, category_id, data_type, weight, min_value, max_value, unit) VALUES
-- Geographic criteria
('distance_km', 'Geographic Distance', 'Physical distance between entities in kilometers', 1, 'numeric', 0.8, 0, 20000, 'km'),
('same_region', 'Same Region', 'Whether entities are in the same administrative region', 1, 'boolean', 0.2, 0, 1, 'boolean'),

-- Industry criteria
('industry_match', 'Industry Alignment', 'How well industries align (0-1 scale)', 2, 'numeric', 0.7, 0, 1, 'score'),
('sector_compatibility', 'Sector Compatibility', 'Compatibility score between business sectors', 2, 'numeric', 0.3, 0, 1, 'score'),

-- Financial criteria
('revenue_score', 'Revenue Score', 'Normalized revenue score (0-1 scale)', 3, 'numeric', 0.4, 0, 1, 'score'),
('credit_rating', 'Credit Rating', 'Financial credit rating score', 3, 'categorical', 0.3, 0, 100, 'points'),
('financial_stability', 'Financial Stability', 'Overall financial stability score', 3, 'numeric', 0.3, 0, 1, 'score'),

-- Experience criteria
('years_in_business', 'Years in Business', 'Number of years the entity has been operating', 4, 'numeric', 0.4, 0, 100, 'years'),
('project_count', 'Project Count', 'Number of relevant projects completed', 4, 'numeric', 0.3, 0, 1000, 'count'),
('success_rate', 'Success Rate', 'Historical success rate percentage', 4, 'numeric', 0.3, 0, 100, 'percent'),

-- Cultural criteria
('values_alignment', 'Values Alignment', 'Alignment of organizational values and culture', 5, 'numeric', 0.6, 0, 1, 'score'),
('communication_style', 'Communication Style', 'Compatibility of communication approaches', 5, 'categorical', 0.4, 0, 1, 'score');

-- Scoring rules that define how criteria are calculated and weighted
CREATE TABLE scoring_rules (
    id INT PRIMARY KEY AUTO_INCREMENT,
    algorithm_id INT NOT NULL COMMENT 'Reference to scoring_algorithms',
    criteria_id INT NOT NULL COMMENT 'Reference to scoring_criteria',
    rule_type ENUM('transformation', 'weighting', 'filtering', 'normalization') NOT NULL COMMENT 'Type of rule',
    rule_config JSON NOT NULL COMMENT 'Configuration for the rule (formulas, thresholds, etc.)',
    priority INT DEFAULT 100 COMMENT 'Rule execution priority (lower numbers execute first)',
    is_active BOOLEAN DEFAULT TRUE COMMENT 'Whether this rule is active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id) ON DELETE CASCADE,
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id) ON DELETE CASCADE,
    INDEX idx_scoring_rules_algorithm (algorithm_id),
    INDEX idx_scoring_rules_criteria (criteria_id),
    INDEX idx_scoring_rules_priority (priority),
    UNIQUE KEY unique_algorithm_criteria (algorithm_id, criteria_id)
);

-- Entities that are being scored (companies, opportunities, users, etc.)
CREATE TABLE entities (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_type_id INT NOT NULL COMMENT 'Reference to entity_types',
    external_id VARCHAR(255) COMMENT 'ID from external systems',
    name VARCHAR(500) NOT NULL COMMENT 'Entity name',
    description TEXT COMMENT 'Entity description',
    metadata JSON COMMENT 'Additional entity data as JSON',
    is_active BOOLEAN DEFAULT TRUE COMMENT 'Whether entity is active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (entity_type_id) REFERENCES entity_types(id) ON DELETE RESTRICT,
    INDEX idx_entities_type (entity_type_id),
    INDEX idx_entities_external_id (external_id),
    INDEX idx_entities_active (is_active)
);

-- Entity attribute values (raw data for scoring)
CREATE TABLE entity_attributes (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_id INT NOT NULL COMMENT 'Reference to entities',
    criteria_id INT NOT NULL COMMENT 'Reference to scoring_criteria',
    value_numeric DECIMAL(15,6) COMMENT 'Numeric value',
    value_text TEXT COMMENT 'Text value',
    value_boolean BOOLEAN COMMENT 'Boolean value',
    value_categorical VARCHAR(255) COMMENT 'Categorical value',
    confidence DECIMAL(3,2) DEFAULT 1.00 COMMENT 'Confidence level (0.0 to 1.0)',
    source VARCHAR(100) COMMENT 'Data source (manual, api, calculated, etc.)',
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (entity_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id) ON DELETE CASCADE,
    INDEX idx_entity_attributes_entity (entity_id),
    INDEX idx_entity_attributes_criteria (criteria_id),
    INDEX idx_entity_attributes_last_updated (last_updated),
    UNIQUE KEY unique_entity_criteria (entity_id, criteria_id)
);

-- Main scores table - stores computed scores
CREATE TABLE scores (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_a_id INT NOT NULL COMMENT 'First entity being scored',
    entity_b_id INT COMMENT 'Second entity (for pairwise scoring, nullable)',
    algorithm_id INT NOT NULL COMMENT 'Reference to scoring_algorithms',
    score_value DECIMAL(10,6) NOT NULL COMMENT 'Computed score value',
    score_normalized DECIMAL(5,4) COMMENT 'Normalized score (0.0 to 1.0)',
    confidence DECIMAL(3,2) DEFAULT 1.00 COMMENT 'Overall confidence in the score',
    status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') DEFAULT 'pending' COMMENT 'Score calculation status',
    computed_at TIMESTAMP NULL COMMENT 'When the score was computed',
    expires_at TIMESTAMP NULL COMMENT 'When this score expires and needs recomputation',
    error_message TEXT COMMENT 'Error message if computation failed',
    metadata JSON COMMENT 'Additional score metadata',

    FOREIGN KEY (entity_a_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (entity_b_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id) ON DELETE RESTRICT,
    INDEX idx_scores_entity_a (entity_a_id),
    INDEX idx_scores_entity_b (entity_b_id),
    INDEX idx_scores_algorithm (algorithm_id),
    INDEX idx_scores_status (status),
    INDEX idx_scores_computed_at (computed_at),
    INDEX idx_scores_value (score_value)
);

-- Score components - breakdown by individual criteria
CREATE TABLE score_components (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL COMMENT 'Reference to scores',
    criteria_id INT NOT NULL COMMENT 'Reference to scoring_criteria',
    raw_value DECIMAL(15,6) COMMENT 'Raw value from entity attributes',
    transformed_value DECIMAL(15,6) COMMENT 'Value after transformation/normalization',
    weighted_value DECIMAL(15,6) COMMENT 'Value after applying weights',
    contribution DECIMAL(10,6) COMMENT 'This component''s contribution to final score',
    confidence DECIMAL(3,2) DEFAULT 1.00 COMMENT 'Confidence in this component',

    FOREIGN KEY (score_id) REFERENCES scores(id) ON DELETE CASCADE,
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id) ON DELETE RESTRICT,
    INDEX idx_score_components_score (score_id),
    INDEX idx_score_components_criteria (criteria_id)
);

-- Historical score tracking
CREATE TABLE score_history (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL COMMENT 'Reference to current scores record',
    previous_score DECIMAL(10,6) COMMENT 'Previous score value',
    new_score DECIMAL(10,6) NOT NULL COMMENT 'New score value',
    change_reason VARCHAR(255) COMMENT 'Reason for score change',
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    changed_by VARCHAR(100) COMMENT 'Who/system triggered the change',
    algorithm_version VARCHAR(20) COMMENT 'Algorithm version used for this score',
    metadata JSON COMMENT 'Additional historical data',

    FOREIGN KEY (score_id) REFERENCES scores(id) ON DELETE CASCADE,
    INDEX idx_score_history_score (score_id),
    INDEX idx_score_history_changed_at (changed_at)
);

-- Score computation jobs/queue
CREATE TABLE score_computations (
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
);

-- ==========================================
-- ADDITIONAL SUPPORTING TABLES
-- ==========================================

-- Score status tracking
CREATE TABLE score_status_history (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL,
    old_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    new_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason VARCHAR(255),

    FOREIGN KEY (score_id) REFERENCES scores(id) ON DELETE CASCADE,
    INDEX idx_score_status_score (score_id),
    INDEX idx_score_status_changed_at (changed_at)
);

-- Scoring performance metrics
CREATE TABLE scoring_metrics (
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
);

-- ==========================================
-- INDEXES FOR PERFORMANCE
-- ==========================================

-- Composite indexes for common queries
CREATE INDEX idx_scores_entities_algorithm ON scores (entity_a_id, entity_b_id, algorithm_id);
CREATE INDEX idx_score_components_score_criteria ON score_components (score_id, criteria_id);
CREATE INDEX idx_entity_attributes_entity_criteria ON entity_attributes (entity_id, criteria_id);

-- ==========================================
-- VIEWS FOR COMMON QUERIES
-- ==========================================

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

    -- Insert new score record with pending status
    INSERT INTO scores (entity_a_id, entity_b_id, algorithm_id, status)
    VALUES (p_entity_a_id, p_entity_b_id, p_algorithm_id, 'computing');

    SET @score_id = LAST_INSERT_ID();

    -- Update status to computing
    UPDATE scores SET status = 'computing', computed_at = NOW() WHERE id = @score_id;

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
    WHERE id = @score_id;

    -- Insert score components (placeholder)
    INSERT INTO score_components (score_id, criteria_id, raw_value, weighted_value, contribution)
    SELECT @score_id, id, 0.5, 0.5, 0.1 FROM scoring_criteria WHERE is_active = TRUE LIMIT 5;

END //

DELIMITER ;

-- ==========================================
-- TRIGGERS FOR AUTOMATION
-- ==========================================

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
INSERT INTO entities (entity_type_id, name, description, metadata) VALUES
(1, 'TechCorp Inc.', 'Technology solutions provider', '{"industry": "Technology", "size": "medium", "location": "Seoul"}'),
(1, 'Global Manufacturing Ltd.', 'Industrial manufacturing company', '{"industry": "Manufacturing", "size": "large", "location": "Busan"}'),
(2, 'AI Development Project', 'Artificial Intelligence research initiative', '{"sector": "Technology", "budget": "high", "timeline": "6_months"}');

-- Insert sample entity attributes
INSERT INTO entity_attributes (entity_id, criteria_id, value_numeric, value_text, source)
SELECT e.id, c.id, 0.8, 'Seoul', 'manual'
FROM entities e, scoring_criteria c
WHERE e.name = 'TechCorp Inc.' AND c.name = 'same_region';

-- ==========================================
-- PERFORMANCE OPTIMIZATION
-- ==========================================

-- Partition scores table by month (if using large datasets)
-- ALTER TABLE scores PARTITION BY RANGE (YEAR(computed_at) * 100 + MONTH(computed_at)) (
--     PARTITION p202401 VALUES LESS THAN (202402),
--     PARTITION p202402 VALUES LESS THAN (202403),
--     ...
-- );

-- ==========================================
-- SECURITY AND ACCESS CONTROL
-- ==========================================

-- Create user for scoring system (adjust as needed)
-- CREATE USER 'scoring_user'@'localhost' IDENTIFIED BY 'your_password';
-- GRANT SELECT, INSERT, UPDATE ON proact_scoring.* TO 'scoring_user'@'localhost';
-- FLUSH PRIVILEGES;

-- ==========================================
-- MAINTENANCE QUERIES
-- ==========================================

-- Clean up expired scores (run daily)
-- DELETE FROM scores WHERE expires_at < NOW() AND status != 'computing';

-- Update outdated scores (run weekly)
-- UPDATE scores SET status = 'outdated' WHERE computed_at < DATE_SUB(NOW(), INTERVAL 7 DAY);

-- Archive old score history (run monthly)
-- DELETE FROM score_history WHERE changed_at < DATE_SUB(NOW(), INTERVAL 30 DAY);

COMMIT;