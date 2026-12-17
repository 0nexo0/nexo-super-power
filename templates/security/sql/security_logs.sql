-- Optional audit table for NXSecurity (server/security.lua). Review, then apply manually.
-- Never run this against a live database without the server owner's approval.
CREATE TABLE IF NOT EXISTS `security_logs` (
    `id`          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `resource`    VARCHAR(64)  NOT NULL,
    `kind`        VARCHAR(32)  NOT NULL,
    `severity`    VARCHAR(8)   NOT NULL,
    `src`         INT          NULL,
    `player_name` VARCHAR(128) NULL,
    `identifiers` VARCHAR(512) NULL,
    `char_id`     VARCHAR(64)  NULL,
    `event_name`  VARCHAR(128) NULL,
    `reason`      VARCHAR(255) NULL,
    `risk`        INT          NOT NULL DEFAULT 0,
    `details`     VARCHAR(512) NULL,
    `created_at`  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_resource_created` (`resource`, `created_at`),
    KEY `idx_kind` (`kind`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
