-- Migration 001: Initial Scoring Schema
-- Created: 2025-01-17
-- Description: Creates the core tables for the scoring system

-- Enable foreign key checks
SET FOREIGN_KEY_CHECKS = 0;

-- ==========================================
-- CORE TABLES FOR SCORING SYSTEM
-- ==========================================

-- Entity types that can be scored
CREATE TABLE IF NOT EXISTS entity_types (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL UNIQUE COMMENT 'Entity type name (company, opportunity, user, etc.)',
    description TEXT COMMENT 'Description of the entity type',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_entity_types_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Categories for scoring criteria
CREATE TABLE IF NOT EXISTS criteria_categories (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE COMMENT 'Category name (geographic, industry, financial, etc.)',
    description TEXT COMMENT 'Description of the category',
    weight DECIMAL(5,4) DEFAULT 1.0000 COMMENT 'Default weight for this category (0.0 to 1.0)',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_criteria_categories_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Scoring algorithms/models
CREATE TABLE IF NOT EXISTS scoring_algorithms (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Individual scoring criteria/factors
CREATE TABLE IF NOT EXISTS scoring_criteria (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Entities that are being scored (companies, opportunities, users, etc.)
CREATE TABLE IF NOT EXISTS entities (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Entity attribute values (raw data for scoring)
CREATE TABLE IF NOT EXISTS entity_attributes (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Main scores table - stores computed scores
CREATE TABLE IF NOT EXISTS scores (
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
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    FOREIGN KEY (entity_a_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (entity_b_id) REFERENCES entities(id) ON DELETE CASCADE,
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id) ON DELETE RESTRICT,
    INDEX idx_scores_entity_a (entity_a_id),
    INDEX idx_scores_entity_b (entity_b_id),
    INDEX idx_scores_algorithm (algorithm_id),
    INDEX idx_scores_status (status),
    INDEX idx_scores_computed_at (computed_at),
    INDEX idx_scores_value (score_value)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Score components - breakdown by individual criteria
CREATE TABLE IF NOT EXISTS score_components (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Historical score tracking
CREATE TABLE IF NOT EXISTS score_history (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Re-enable foreign key checks
SET FOREIGN_KEY_CHECKS = 1;

-- Insert default data
INSERT IGNORE INTO entity_types (name, description) VALUES
('company', 'Business/company entities that can form partnerships'),
('opportunity', 'Business opportunities or projects'),
('user', 'Individual users in the system'),
('location', 'Geographic locations/regions');

INSERT IGNORE INTO criteria_categories (name, description, weight) VALUES
('geographic', 'Location and geographic proximity factors', 0.25),
('industry', 'Industry sector and specialization alignment', 0.30),
('financial', 'Financial stability and capacity indicators', 0.20),
('experience', 'Past performance and experience metrics', 0.15),
('cultural', 'Organizational culture and values alignment', 0.10);

INSERT IGNORE INTO scoring_algorithms (name, description, version, config) VALUES
('partner_match_v1', 'Partner matching algorithm for business opportunities', '1.0',
 '{"type": "weighted_sum", "normalization": "min_max", "weights": {"geographic": 0.25, "industry": 0.30, "financial": 0.20, "experience": 0.15, "cultural": 0.10}}'),
('opportunity_scoring_v1', 'Opportunity relevance scoring for companies', '1.0',
 '{"type": "weighted_sum", "normalization": "z_score", "weights": {"industry": 0.40, "financial": 0.30, "experience": 0.20, "geographic": 0.10}}');

COMMIT;